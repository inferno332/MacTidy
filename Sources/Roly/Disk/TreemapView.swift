// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct TreemapView: View {
    let entries: [DiskReport.Entry]
    let total: Int64
    /// Size change per path since the baseline scan.
    let growth: [String: Int64]
    let selected: Set<String>
    var highlightedPath: String? = nil
    var onHoverPath: ((String?) -> Void)? = nil
    let open: (DiskReport.Entry) -> Void
    let trash: (DiskReport.Entry) -> Void
    let preview: (DiskReport.Entry) -> Void
    let toggle: (DiskReport.Entry) -> Void
    let showList: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        // Beyond this many, tiles are too small to read or click.
        let slots = Treemap.slots(for: entries)
        GeometryReader { area in
            let tiles = Treemap.layout(slots.map(\.weight), in: CGRect(origin: .zero, size: area.size))
            ForEach(Array(zip(slots, tiles).enumerated()), id: \.element.0.id) { rank, pair in
                let (slot, tile) = pair
                Group {
                    switch slot {
                    case .entry(let entry):
                        TreemapTile(
                            entry: entry,
                            total: total,
                            color: entry.isDir ? CottonCenoteStage.mineralColor(rank: rank, dark: dark) : .gray,
                            isSelected: selected.contains(entry.path),
                            isStageHighlighted: highlightedPath == entry.path,
                            growth: growth[entry.path],
                            size: tile.size,
                            onHoverChange: { inside in
                                if inside { onHoverPath?(entry.path) }
                                else if highlightedPath == entry.path { onHoverPath?(nil) }
                            },
                            open: open,
                            trash: trash,
                            preview: preview,
                            toggle: toggle
                        )
                    case .smaller(let count, let size):
                        smallerTile(count: count, size: size, tile: tile.size)
                    }
                }
                .offset(x: tile.minX, y: tile.minY)
            }
        }
        .overlay {
            if slots.isEmpty { ContentUnavailableView("Empty Folder", systemImage: "folder") }
        }
    }

    private func smallerTile(count: Int, size: Int64, tile: CGSize) -> some View {
        Button(action: showList) {
            RoundedRectangle(cornerRadius: 4)
                .fill(.primary.opacity(0.04))
                .overlay(alignment: .topLeading) {
                    if tile.width > 64, tile.height > 36 {
                        VStack(alignment: .leading) {
                            Text("\(count) smaller items").font(.callout.weight(.medium)).lineLimit(1)
                            Text(bytes(size)).font(.caption).monospacedDigit()
                        }
                        .padding(8)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: max(tile.width - 3, 0), height: max(tile.height - 3, 0))
        .help("\(count) smaller items, \(bytes(size)). Show the list.")
    }
}
