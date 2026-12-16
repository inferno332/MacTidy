// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension [CleanItem] {
    /// The rows as a Markdown table, to paste into a note or a message.
    public func markdownTable(category: (CleanCategory) -> String) -> String {
        let header = [String(localized: "Group"), String(localized: "Name"), String(localized: "Path"), String(localized: "Size")]
        let rows = map { item in
            [category(item.category), item.title, (item.location as NSString).abbreviatingWithTildeInPath,
             item.size.formatted(.byteCount(style: .file))]
        }
        return ([header, header.map { _ in "---" }] + rows)
            .map { "| " + $0.map(Self.cell).joined(separator: " | ") + " |" }.joined(separator: "\n")
    }

    /// A file name may hold a bar or a line break, which would break the table.
    private static func cell(_ text: String) -> String {
        text.replacing("\\", with: "\\\\").replacing("|", with: "\\|").replacing(/\s*[\r\n]+\s*/, with: " ")
    }
}
