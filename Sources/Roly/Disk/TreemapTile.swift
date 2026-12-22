// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct TreemapTile: View {
    let entry: DiskReport.Entry
    let total: Int64
    let color: Color
    let isSelected: Bool
    var isStageHighlighted: Bool = false
    let growth: Int64?
    let size: CGSize
    var onHoverChange: ((Bool) -> Void)? = nil
    let open: (DiskReport.Entry) -> Void
    let trash: (DiskReport.Entry) -> Void
    let preview: (DiskReport.Entry) -> Void
    let toggle: (DiskReport.Entry) -> Void
    @State private var isHovered = false

    var body: some View {
        let active = isHovered || isStageHighlighted
        let tileW = max(size.width - 3, 0)
        let tileH = max(size.height - 3, 0)

        Button(action: openFolder) {
            let tileShape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            tileShape
                .fill(color.opacity(active ? 0.62 : 0.44))
                .strokeBorder(
                    isSelected ? Color.primary.opacity(0.92) : (active ? Color.primary.opacity(0.50) : Color.primary.opacity(0.14)),
                    lineWidth: isSelected ? 2 : (active ? 1.4 : 1)
                )
                .overlay(alignment: .topLeading) {
                    if tileW > 56, tileH > 32 {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(entry.name)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                if tileW > 135, tileH > 54, total > 0 {
                                    Spacer(minLength: 4)
                                    Text(DiskShare.percentText(entry.size, of: total))
                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            if tileW > 68, tileH > 48 {
                                HStack(spacing: 6) {
                                    Text(entry.sizeText)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                    if tileW > 165, let growth, growth > 0 {
                                        Text(verbatim: "+\(bytes(growth))")
                                            .foregroundStyle(.primary.opacity(0.85))
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                }
                                .font(.system(size: 11, design: .monospaced))
                                .monospacedDigit()
                            }
                        }
                        .padding(8)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: tileW, height: tileH)
        .onHover { inside in
            isHovered = inside
            onHoverChange?(inside)
        }
        .help("\(entry.name), \(entry.sizeText), \(DiskShare.percentText(entry.size, of: total))")
        .accessibilityLabel("\(entry.name), \(entry.sizeText)")
        .contextMenu { DiskEntryMenu(entry: entry, isSelected: isSelected, open: openFolder, trash: { trash(entry) }, preview: { preview(entry) }, toggle: { toggle(entry) }) }
    }

    private func openFolder() {
        // A file has nothing inside, so show the file itself.
        if entry.isDir { open(entry) } else { preview(entry) }
    }
}
