// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct PreviewEntry: Equatable, Sendable {
    public let section: String
    public let path: String
    public let size: Int64
}

/// Parsers for the text Mole prints or writes during a dry run.
public enum MolePreview {
    /// Lines look like `/path  # 4.2MB` under `=== Section ===` headers. Entries
    /// inside another listed folder are dropped, since that folder covers them.
    public static func parseCleanList(_ text: String) -> [PreviewEntry] {
        var section = ""
        var entries: [PreviewEntry] = []
        for line in text.split(separator: "\n") {
            if line.hasPrefix("=== "), line.hasSuffix(" ===") {
                section = String(line.dropFirst(4).dropLast(4))
            } else if line.hasPrefix("/"), let mark = line.range(of: "  # ", options: .backwards) {
                let note = line[mark.upperBound...].prefix { $0 != "," }
                entries.append(.init(
                    section: section, path: String(line[..<mark.lowerBound]), size: bytes(String(note)) ?? 0))
            }
        }
        return removingNested(entries)
    }

    /// Lines look like `✓ [DRY RUN] ~/project/node_modules, 1.4GB`.
    public static func parsePurge(_ text: String, home: String) -> [PreviewEntry] {
        let plain = text.replacing(/\u{1B}\[[0-9;]*[A-Za-z]/, with: "")
        return removingNested(plain.split(separator: "\n").compactMap { line in
            guard let tag = line.range(of: "[DRY RUN] "),
                  let comma = line.range(of: ", ", options: .backwards),
                  comma.lowerBound > tag.upperBound,
                  let size = bytes(String(line[comma.upperBound...])) else { return nil }
            var path = String(line[tag.upperBound..<comma.lowerBound])
            if path.hasPrefix("~/") { path = home + path.dropFirst(1) }
            return path.hasPrefix("/") ? PreviewEntry(section: "Project", path: path, size: size) : nil
        })
    }

    static func removingNested(_ entries: [PreviewEntry]) -> [PreviewEntry] {
        let all = Set(entries.map(\.path))
        var seen = Set<String>()
        return entries.filter { entry in
            guard seen.insert(entry.path).inserted else { return false }
            var parent = (entry.path as NSString).deletingLastPathComponent
            while parent.count > 1 {
                if all.contains(parent) { return false }
                parent = (parent as NSString).deletingLastPathComponent
            }
            return true
        }
    }

    /// Mole prints decimal units: `546B`, `12.8MB`, `4.19GB`.
    static func bytes(_ text: String) -> Int64? {
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: /([0-9.]+)\s*(B|KB|MB|GB|TB)/),
              let value = Double(match.1) else { return nil }
        let scale: Double = switch match.2 {
        case "KB": 1e3
        case "MB": 1e6
        case "GB": 1e9
        case "TB": 1e12
        default: 1
        }
        return Int64(value * scale)
    }
}
