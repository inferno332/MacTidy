// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Checks and small repairs that `mo optimize` also does. Only reads, except
/// where a function says otherwise.
public enum SystemUpkeep {
    static let sqlite = URL(filePath: "/usr/bin/sqlite3")

    // MARK: Spotlight

    /// Nil when macOS did not answer.
    public static func spotlightIsIndexing() async -> Bool? {
        guard let output = try? await CommandRunner.run(URL(filePath: "/usr/bin/mdutil"), ["-s", "/"]) else { return nil }
        return parseSpotlight(String(decoding: output, as: UTF8.self))
    }

    static func parseSpotlight(_ text: String) -> Bool? {
        let text = text.lowercased()
        if text.contains("indexing disabled") { return false }
        if text.contains("indexing enabled") { return true }
        return nil
    }

    // MARK: Touch ID for sudo

    public static let touchIDFiles = ["/etc/pam.d/sudo_local", "/etc/pam.d/sudo"].map { URL(filePath: $0) }

    /// True when sudo accepts Touch ID. Only reads the files.
    public static func touchIDForSudo(files: [URL] = touchIDFiles) -> Bool {
        files.contains { (try? String(contentsOf: $0, encoding: .utf8)).map(hasTouchID) ?? false }
    }

    static func hasTouchID(_ text: String) -> Bool {
        text.split(whereSeparator: \.isNewline).contains { line in
            let line = line.trimmingCharacters(in: .whitespaces)
            return !line.hasPrefix("#") && line.contains("pam_tid.so")
        }
    }

    // MARK: Download history

    public static let downloadHistory = URL.homeDirectory.appending(path: "Library/Preferences/com.apple.LaunchServices.QuarantineEventsV2")

    /// How many downloads macOS remembers. Nil when there is no history file or it cannot be read.
    public static func downloadCount(file: URL = downloadHistory) async -> Int? {
        guard FileManager.default.fileExists(atPath: file.path),
              let output = try? await CommandRunner.run(sqlite, ["-readonly", file.path, "SELECT COUNT(*) FROM LSQuarantineEvent;"])
        else { return nil }
        return Int(String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Forgets where downloaded files came from. Files keep their quarantine
    /// flag, so Gatekeeper still checks them. A copy of the old history goes
    /// to the Trash first, so nothing is lost for good.
    public static func clearDownloadHistory(file: URL = downloadHistory, trash: (URL) throws -> Void = trashCopy) async throws {
        let copy = FileManager.default.temporaryDirectory
            .appending(path: "Download History \(Date.now.formatted(.iso8601.year().month().day())).sqlite")
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.copyItem(at: file, to: copy)
        try trash(copy)
        _ = try await CommandRunner.run(sqlite, [file.path, "DELETE FROM LSQuarantineEvent; VACUUM;"])
    }

    public static func trashCopy(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }

    // MARK: Database compaction

    public struct Database: Equatable, Sendable {
        public let path: String
        /// The app that writes it. It has to be closed while the file is compacted.
        public let appID: String
        public let appName: String
    }

    public enum Compaction: Equatable, Sendable { case compacted, alreadyCompact, appOpen(String), tooLarge, failed }

    /// Mole's size limit: compacting a larger file takes long and needs as much free space again.
    static let maxSize: Int64 = 100_000_000

    public static func databases(library: URL = URL.homeDirectory.appending(path: "Library")) -> [Database] {
        let files = FileManager.default
        let mail = library.appending(path: "Mail")
        let mailFiles = ((try? files.contentsOfDirectory(atPath: mail.path)) ?? []).filter { $0.hasPrefix("V") }.sorted().flatMap { version in
            let folder = mail.appending(path: "\(version)/MailData")
            return ((try? files.contentsOfDirectory(atPath: folder.path)) ?? [])
                .filter { $0.hasPrefix("Envelope Index") && !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
                .sorted().map { folder.appending(path: $0).path }
        }
        let candidates = mailFiles.map { Database(path: $0, appID: "com.apple.mail", appName: "Mail") } + [
            Database(path: library.appending(path: "Messages/chat.db").path, appID: "com.apple.MobileSMS", appName: "Messages"),
            Database(path: library.appending(path: "Safari/History.db").path, appID: "com.apple.Safari", appName: "Safari"),
            Database(path: library.appending(path: "Safari/TopSites.db").path, appID: "com.apple.Safari", appName: "Safari"),
        ]
        return candidates.filter { files.fileExists(atPath: $0.path) }
    }

    /// Worth it only when at least 5% of the file is free pages, as in Mole.
    static func needsCompaction(pages: Int, freePages: Int) -> Bool { pages > 0 && freePages * 100 >= pages * 5 }

    /// Compacts one database. Skips it while its app is open, and checks that
    /// it is intact first, so a damaged file is never rewritten.
    public static func compact(_ database: Database, openApps: Set<String>) async -> Compaction {
        if openApps.contains(database.appID) { return .appOpen(database.appName) }
        let size = (try? FileManager.default.attributesOfItem(atPath: database.path)[.size] as? Int64) ?? 0
        if size > maxSize { return .tooLarge }
        do {
            let pages = try await query(database.path, "PRAGMA page_count; PRAGMA freelist_count;").compactMap { Int($0) }
            guard pages.count == 2 else { return .failed }
            if !needsCompaction(pages: pages[0], freePages: pages[1]) { return .alreadyCompact }
            guard try await query(database.path, "PRAGMA integrity_check;") == ["ok"] else { return .failed }
            _ = try await CommandRunner.run(sqlite, [database.path, "VACUUM;"])
            return .compacted
        } catch {
            return .failed
        }
    }

    private static func query(_ path: String, _ sql: String) async throws -> [String] {
        let output = try await CommandRunner.run(sqlite, ["-readonly", path, sql])
        return String(decoding: output, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
    }
}
