// SPDX-License-Identifier: GPL-3.0-or-later
import CryptoKit
import Foundation

/// Finds files with exactly the same content. One copy of each is kept and
/// reported apart, so the caller can make sure it is never offered for removal.
public struct DuplicateFinder: Sendable {
    public struct Result: Sendable {
        public var items: [CleanItem] = []
        public var kept: Set<String> = []
    }

    private struct File { let path: String; let size: Int64; let created: Double; let stamp: FileStamp }
    /// Enough to tell most files apart without reading them whole.
    private static let start = 64 << 10

    private let home: String
    public init(home: String = URL.homeDirectory.path) { self.home = home }

    public func scan(minimum: Int64 = 20_000_000) async -> Result {
        let found = try? await CommandRunner.run(
            URL(filePath: "/usr/bin/mdfind"), ["-0", "-onlyin", home, "kMDItemFSSize > \(minimum)"])
        let paths = String(decoding: found ?? Data(), as: UTF8.self).split(separator: "\0").map(String.init)
        return group(paths.filter { CleanScanner.isPersonalFile($0, home: home) })
    }

    func group(_ paths: [String]) -> Result {
        var bySize: [Int64: [File]] = [:], seen = Set<UInt64>()
        for path in paths {
            var info = stat()
            // The stamp is taken before the content is read, so a later change shows.
            // Hard links are one file. Reading a file that lives only in
            // iCloud would download it.
            guard lstat(path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size > 0,
                  info.st_flags & UInt32(SF_DATALESS) == 0, seen.insert(info.st_ino).inserted else { continue }
            bySize[info.st_size, default: []].append(
                .init(path: path, size: info.st_size, created: Double(info.st_birthtimespec.tv_sec), stamp: FileStamp(info)))
        }
        var result = Result()
        for files in bySize.values where files.count > 1 {
            // Only files that start the same are read to the end.
            for copies in Self.alike(files, upTo: Self.start).flatMap({ Self.alike($0) }) {
                let sorted = copies.sorted { ($0.created, $0.path) < ($1.created, $1.path) }
                let original = sorted[0].path, kept = KeptCopy(path: original, stamp: sorted[0].stamp)
                result.kept.insert(original)
                let shown = original.hasPrefix(home) ? "~" + original.dropFirst(home.count) : original
                result.items += sorted.dropFirst().map { file in
                    CleanItem(category: .duplicate, title: String(localized: "\((file.path as NSString).lastPathComponent), same as \(shown)"),
                              location: file.path, requests: [.init(path: file.path, size: file.size, purpose: .userFile, stamp: file.stamp, kept: kept)])
                }
            }
        }
        if Task.isCancelled { return Result() }
        result.items.sort { $0.size > $1.size }
        return result
    }

    /// Groups of two or more files with the same content, up to `limit` bytes.
    private static func alike(_ files: [File], upTo limit: Int = .max) -> [[File]] {
        var same: [SHA256.Digest: [File]] = [:]
        for file in files {
            if let digest = digest(file.path, upTo: limit) { same[digest, default: []].append(file) }
        }
        return same.values.filter { $0.count > 1 }
    }

    /// Nil when the file cannot be read or the search was cancelled.
    private static func digest(_ path: String, upTo limit: Int) -> SHA256.Digest? {
        guard !Task.isCancelled, let file = try? FileHandle(forReadingFrom: URL(filePath: path)) else { return nil }
        defer { try? file.close() }
        var hash = SHA256(), left = limit
        do {
            while try autoreleasepool(invoking: {
                guard left > 0, let part = try file.read(upToCount: min(left, 4 << 20)), !part.isEmpty else { return false }
                hash.update(data: part)
                left -= part.count
                return !Task.isCancelled
            }) {}
        } catch { return nil }
        return Task.isCancelled ? nil : hash.finalize()
    }
}
