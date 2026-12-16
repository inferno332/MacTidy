// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct TreemapTile: View {
    let entry: DiskReport.Entry
    let total: Int64
    let color: Color
    let isSelected: Bool
    let growth: Int64?
    let size: CGSize
    let open: (DiskReport.Entry) -> Void
    let trash: (DiskReport.Entry) -> Void
    let preview: (DiskReport.Entry) -> Void
    let toggle: (DiskReport.Entry) -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: openFolder) {
            RoundedRectangle(cornerRadius: 5)
                .fill(color.opacity(isHovered ? 0.6 : 0.4).gradient)
                .strokeBorder(isSelected ? Color.accentColor : color.opacity(isHovered ? 0.9 : 0.4), lineWidth: isSelected ? 3 : 1)
                .overlay(alignment: .topLeading) {
                    if size.width > 64, size.height > 36 {
                        VStack(alignment: .leading) {
                            Text(entry.name).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                            HStack(spacing: 6) {
                                Text(entry.sizeText)
                                if let growth, growth > 0 { Text(verbatim: "+\(bytes(growth))").foregroundStyle(.primary) }
                            }
                            .font(.caption).monospacedDigit()
                        }
                        .padding(8)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: max(size.width - 3, 0), height: max(size.height - 3, 0))
        .onHover { isHovered = $0 }
        .help("\(entry.name), \(entry.sizeText), \(DiskShare.percentText(entry.size, of: total))")
        .accessibilityLabel("\(entry.name), \(entry.sizeText)")
        .contextMenu { DiskEntryMenu(entry: entry, isSelected: isSelected, open: openFolder, trash: { trash(entry) }, preview: { preview(entry) }, toggle: { toggle(entry) }) }
    }

    private func openFolder() {
        // A file has nothing inside, so show the file itself.
        if entry.isDir { open(entry) } else { preview(entry) }
    }
}
