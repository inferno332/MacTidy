// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

public enum CleanCategory: String, CaseIterable, Identifiable, Sendable {
    case appCache, browser, developer, project, installer, duplicate, largeFile, orphan, aiSession, other
    public var id: Self { self }
    /// Apps and tools rebuild these on their own.
    public var isRebuildable: Bool { self == .appCache || self == .browser || self == .developer }
}

/// One row to review. It may cover several files in the same place.
public struct CleanItem: Identifiable, Equatable, Sendable {
    public let category: CleanCategory
    public let title: String
    public let location: String
    public let requests: [RequestInfo]
    public var id: String { "\(category.rawValue):\(location)" }
    public var size: Int64 { requests.reduce(0) { $0 + $1.size } }
    /// A file of the user's own, worth a look before it is selected.
    public var previewURL: URL? {
        [.duplicate, .largeFile, .installer].contains(category) ? requests.first.map { URL(filePath: $0.path) } : nil
    }

    public struct RequestInfo: Equatable, Sendable {
        public let path: String
        public let size: Int64
        public let purpose: PathGuard.Purpose
        public var removal: RemovalRequest { .init(path: path, size: size, purpose: purpose) }
    }

    /// The same row with fewer files, or nil when none is left.
    public func keeping(_ isKept: (RequestInfo) -> Bool) -> CleanItem? {
        let rest = requests.filter(isKept)
        return rest.isEmpty ? nil : CleanItem(category: category, title: title, location: location, requests: rest)
    }
}

extension [CleanItem] {
    /// Leaves out files that move anyway, because a folder around them is in the
    /// list too. Each path stays once.
    public var withoutNested: [CleanItem] {
        let paths = Set(flatMap(\.requests).map(\.path))
        var seen = Set<String>()
        return compactMap { item in
            item.keeping { request in
                var folder = (request.path as NSString).deletingLastPathComponent
                while folder.count > 1 {
                    if paths.contains(folder) { return false }
                    folder = (folder as NSString).deletingLastPathComponent
                }
                return seen.insert(request.path).inserted
            }
        }
    }

    /// Drops rows already listed under another heading, rows on the Always Skip
    /// list, and rows that hold the last copy of a duplicate, also when that
    /// copy sits deep inside a folder.
    public func usable(listed: Set<String>, kept: Set<String>, protected: [String]) -> [CleanItem] {
        var holdsKept = kept
        for path in kept {
            var folder = (path as NSString).deletingLastPathComponent
            while folder.count > 1, holdsKept.insert(folder).inserted { folder = (folder as NSString).deletingLastPathComponent }
        }
        return filter { item in
            !item.requests.contains { listed.contains($0.path) || holdsKept.contains($0.path) || ProtectedPaths.blocks($0.path, protected) }
        }
    }
}

public struct CleanScanner: Sendable {
    private let home: String
    public init(home: String = URL.homeDirectory.path) { self.home = home }

    public func caches(from entries: [PreviewEntry]) -> [CleanItem] {
        // Emptying the Trash is permanent, so that stays in Finder.
        let usable = entries.filter { !$0.path.hasPrefix(home + "/.Trash/") }
        let groups = Dictionary(grouping: usable) { entry in
            GroupKey(category: category(entry), location: groupLocation(entry.path))
        }
        return groups.map { key, entries in
            CleanItem(
                category: key.category, title: title(key.location), location: key.location,
                requests: entries.map { .init(path: $0.path, size: $0.size, purpose: .cache) })
        }
        .sorted { $0.size > $1.size }
    }

    public func projects(from entries: [PreviewEntry]) -> [CleanItem] {
        entries.map { entry in
            let parts = entry.path.split(separator: "/")
            return CleanItem(
                category: .project, title: parts.suffix(2).joined(separator: "/"), location: entry.path,
                requests: [.init(path: entry.path, size: entry.size, purpose: .userFile)])
        }
        .sorted { $0.size > $1.size }
    }

    public func installers() async -> [CleanItem] {
        let types: Set<String> = ["dmg", "pkg", "iso", "xip", "mpkg"]
        return ["Downloads", "Desktop"].flatMap { folder in
            files(in: URL(filePath: home).appending(path: folder), depth: 2) { types.contains($0.pathExtension.lowercased()) }
        }
        .map { single($0, category: .installer) }
        .sorted { $0.size > $1.size }
    }

    private static let largeTypes: Set<String> = [
        "mov", "mp4", "m4v", "mkv", "avi", "webm", "wav", "aiff", "flac", "zip", "rar", "7z", "gz", "tgz", "bz2", "xz",
        "tar", "deb", "ipa", "apk", "ipsw", "gguf", "safetensors", "ckpt", "pt", "psd", "sketch", "vmdk", "ova", "qcow2",
    ]

    /// Big stand-alone files nobody opened lately. Spotlight answers this, so
    /// no folder is walked. Databases and files inside packages are left out.
    public func largeFiles(minimum: Int64 = 200_000_000, unusedFor days: Int = 90, now: Date = .now) async -> [CleanItem] {
        let found = try? await CommandRunner.run(
            URL(filePath: "/usr/bin/mdfind"), ["-0", "-onlyin", home, "kMDItemFSSize > \(minimum)"])
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        return String(decoding: found ?? Data(), as: UTF8.self).split(separator: "\0").map(String.init)
            .filter { Self.isLargeFile($0, home: home) }
            .filter { path in
                let dates = try? URL(filePath: path).resourceValues(forKeys: [.contentModificationDateKey, .addedToDirectoryDateKey])
                let used = MDItemCreate(nil, path as CFString).flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
                let latest = [dates?.contentModificationDate, dates?.addedToDirectoryDate, used].compactMap(\.self).max()
                return latest.map { $0 < limit } ?? false
            }
            .map { single(URL(filePath: $0), category: .largeFile) }
            .sorted { $0.size > $1.size }
    }

    static func isLargeFile(_ path: String, home: String) -> Bool {
        largeTypes.contains((path.lowercased() as NSString).pathExtension) && isPersonalFile(path, home: home)
    }

    /// True for a file of the user's own, not one that belongs to an app,
    /// a package or a hidden folder.
    static func isPersonalFile(_ path: String, home: String) -> Bool {
        guard path.hasPrefix(home + "/") else { return false }
        let parts = path.dropFirst(home.count + 1).split(separator: "/").map { $0.lowercased() }
        guard let name = parts.last, !(name as NSString).pathExtension.isEmpty else { return false }
        // A folder with an extension is a package, such as a photo library.
        return parts[0] != "library" && !parts.contains { $0.hasPrefix(".") }
            && !parts.dropLast().contains { !($0 as NSString).pathExtension.isEmpty || $0 == "node_modules" }
    }

    /// Conversation files from AI coding tools that were not touched recently.
    /// Only session files match, so settings and memory are left alone.
    public func aiSessions(olderThan days: Int = 60, now: Date = .now) async -> [CleanItem] {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        let tools = [("Claude Code", ".claude/projects"), ("Codex", ".codex/sessions"),
                     (String(localized: "Codex (archived)"), ".codex/archived_sessions")]
        return tools.compactMap { name, folder in
            let root = URL(filePath: home).appending(path: folder)
            let old = files(in: root, depth: 8) { file in
                guard file.lastPathComponent.hasSuffix(".jsonl") || file.lastPathComponent.hasSuffix(".jsonl.zst"),
                      let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                else { return false }
                return date < limit
            }
            guard !old.isEmpty else { return nil }
            return CleanItem(
                category: .aiSession, title: String(localized: "\(name): \(old.count) sessions older than \(days) days"), location: root.path,
                requests: old.map { .init(path: $0.path, size: FileSize.allocated(at: $0), purpose: .userFile) })
        }
    }

    private struct GroupKey: Hashable { let category: CleanCategory; let location: String }

    private func category(_ entry: PreviewEntry) -> CleanCategory {
        switch entry.section {
        case "User essentials", "App caches", "Application Support", "Apps & utilities": .appCache
        case "Browsers": .browser
        case "Developer tools": .developer
        default: .other
        }
    }

    /// `~/Library/Caches/Foo/a` and `~/Library/Caches/Foo/b` share one row.
    private func groupLocation(_ path: String) -> String {
        guard path.hasPrefix(home + "/") else { return (path as NSString).deletingLastPathComponent }
        let parts = path.dropFirst(home.count + 1).split(separator: "/")
        let depth = parts.first == "Library" ? 3 : 2
        return home + "/" + parts.prefix(depth).joined(separator: "/")
    }

    private func title(_ location: String) -> String {
        let name = (location as NSString).lastPathComponent
        return location.hasPrefix(home) ? name : String(localized: "System temporary files (\(name))")
    }

    private func single(_ url: URL, category: CleanCategory) -> CleanItem {
        CleanItem(
            category: category, title: url.lastPathComponent, location: url.path,
            requests: [.init(path: url.path, size: FileSize.allocated(at: url), purpose: .userFile)])
    }

    private func files(in root: URL, depth: Int, where matches: (URL) -> Bool) -> [URL] {
        let walker = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsPackageDescendants, .skipsHiddenFiles])
        var found: [URL] = []
        while let file = walker?.nextObject() as? URL {
            if Task.isCancelled { break }
            if let level = walker?.level, level >= depth { walker?.skipDescendants() }
            if matches(file) { found.append(file) }
        }
        return found
    }
}
