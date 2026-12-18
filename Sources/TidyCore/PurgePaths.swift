// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The folders that `mo purge` searches for project build folders. Shared with
/// Mole's own file, so a change here also applies in Terminal. When the list
/// is empty, Mole finds project folders by itself.
public struct PurgePaths: Sendable {
    public let file: URL
    private let home: String

    public init(
        file: URL = URL.homeDirectory.appending(path: ".config/mole/purge_paths"),
        home: String = URL.homeDirectory.path
    ) {
        self.file = file
        self.home = home
    }

    /// Full paths, in the file's order, without comments or repeats.
    public func read() -> [String] {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        return Self.parse(text, home: home)
    }

    /// Keeps the comments at the top of the file and writes home paths with `~`.
    public func write(_ paths: [String]) throws {
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(Self.render(paths, keeping: old, home: home).utf8).write(to: file, options: .atomic)
    }

    static func parse(_ text: String, home: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
            let path = line == "~" ? home : line.hasPrefix("~/") ? home + line.dropFirst() : line
            return seen.insert(path).inserted ? path : nil
        }
    }

    static func render(_ paths: [String], keeping old: String, home: String) -> String {
        var header = old.split(separator: "\n", omittingEmptySubsequences: false)
            .prefix { $0.hasPrefix("#") }.joined(separator: "\n")
        if header.isEmpty {
            header = "# Mole Purge Paths - Directories to scan for project artifacts\n# Add one path per line (supports ~ for home directory)"
        }
        var seen = Set<String>()
        let lines = paths.filter { seen.insert($0).inserted }.map { path in
            path == home ? "~" : path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
        }
        return ([header, ""] + lines).joined(separator: "\n") + "\n"
    }
}
