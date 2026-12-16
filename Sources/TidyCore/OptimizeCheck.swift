// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The result of `mo optimize --dry-run`: what each part would change.
public struct OptimizeCheck: Equatable, Sendable {
    public enum Verdict: Equatable, Sendable { case fine, worthDoing, notAvailable }

    public struct Section: Equatable, Sendable, Identifiable {
        public let title: String
        /// Mole's own words for what it found.
        public let lines: [String]
        public var id: String { title }

        public var verdict: Verdict {
            let text = lines.joined(separator: " ").lowercased()
            if ["skipped", "unavailable", "not available", "close these apps"].contains(where: text.contains) { return .notAvailable }
            return lines.allSatisfy(Self.isSettled) ? .fine : .worthDoing
        }

        /// A line that says nothing needs doing.
        private static func isSettled(_ line: String) -> Bool {
            let text = line.lowercased()
            // Whole words only: "database cleaned" is something Mole would do.
            return text.hasPrefix("no ") || text.contains(/\b(already|healthy|valid|verified|optimal|clean)\b/)
        }
    }

    /// The only arguments MacTidy ever gives `mo optimize`. Without `--dry-run`
    /// Mole would change the system.
    public static let arguments = ["optimize", "--dry-run"]

    public let sections: [Section]
    public let date: Date

    public init(sections: [Section], date: Date = .now) {
        self.sections = sections
        self.date = date
    }

    public func sections(_ verdict: Verdict) -> [Section] { sections.filter { $0.verdict == verdict } }

    /// Sections start with a `➤` line; their results follow as `→` or `◎` lines.
    /// Anything before the first section, and the summary after it, is ignored.
    public static func parse(_ output: String, date: Date = .now) -> OptimizeCheck {
        var sections: [Section] = []
        var title: String?
        var lines: [String] = []
        func finish() {
            if let title, !lines.isEmpty { sections.append(Section(title: title, lines: lines)) }
            title = nil
            lines = []
        }
        for raw in output.replacing(/\u{1B}\[[0-9;]*[A-Za-z]/, with: "").split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("➤") {
                finish()
                title = String(line.dropFirst()).trimmingCharacters(in: .whitespaces)
            } else if title != nil, line.hasPrefix("→") || line.hasPrefix("◎") {
                lines.append(String(line.dropFirst()).trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("=") {
                finish()
            }
        }
        finish()
        return OptimizeCheck(sections: sections, date: date)
    }
}

extension MoleCLI {
    public func optimizeCheck() async throws -> OptimizeCheck {
        OptimizeCheck.parse(String(decoding: try await run(OptimizeCheck.arguments), as: UTF8.self))
    }
}
