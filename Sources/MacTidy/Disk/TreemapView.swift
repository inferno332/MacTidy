// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct TreemapView: View {
    let entries: [DiskReport.Entry]
    let open: (DiskReport.Entry) -> Void
    let trash: (DiskReport.Entry) -> Void
    let preview: (DiskReport.Entry) -> Void

    /// Colours only separate neighbours; grey marks single files.
    private static let palette: [Color] = [.orange, .blue, .purple, .teal, .pink, .green, .indigo, .brown]

    var body: some View {
        // Beyond this many, tiles are too small to read or click.
        let shown = Array(entries.prefix { $0.size > 0 }.prefix(60))
        GeometryReader { area in
            let tiles = Treemap.layout(shown.map { Double($0.size) }, in: CGRect(origin: .zero, size: area.size))
            ForEach(Array(zip(shown, tiles).enumerated()), id: \.element.0.id) { rank, pair in
                let (entry, tile) = pair
                TreemapTile(entry: entry, color: entry.isDir ? Self.palette[rank % Self.palette.count] : .gray, size: tile.size, open: open, trash: trash, preview: preview)
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
        .overlay {
            if shown.isEmpty { ContentUnavailableView("Empty Folder", systemImage: "folder") }
        }
    }
}
