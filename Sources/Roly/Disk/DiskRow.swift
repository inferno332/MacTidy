// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

struct DiskRow: View {
    let entry: DiskReport.Entry
    let total: Int64
    let growth: Int64?
    /// The colour of its paper in the map.
    let color: Color
    var compact = false
    let open: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            TornPaper(seed: TornPaper.seed(for: entry.path), depth: 1.5)
                .fill(color)
                .frame(width: 11, height: 18)
                .accessibilityHidden(true)
            AppIcon(url: URL(filePath: entry.path), fallback: entry.isDir ? "folder" : "doc", size: 20)
            Text(entry.name)
                .foregroundStyle(ink)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            if !compact, let growth {
                Text("\(growth > 0 ? "+" : "−")\(bytes(abs(growth)))")
                    .font(.callout).monospacedDigit()
                    .foregroundStyle(muted)
                    .help("Change since the earlier scan")
            }
            FillBar(value: total > 0 ? min(Double(entry.size) / Double(total), 1) : 0, color: color, height: compact ? 6 : 8)
                .frame(width: compact ? 68 : 120).accessibilityHidden(true)
            Text(entry.sizeText).foregroundStyle(ink).monospacedDigit().frame(width: compact ? 82 : 100, alignment: .trailing).help(entry.sizeHelp)
            if !compact {
                Text(DiskShare.percentText(entry.size, of: total)).monospacedDigit().foregroundStyle(muted)
                    .frame(width: 40, alignment: .trailing)
            }
            Button(action: open) {
                Label("Open", systemImage: "chevron.right").frame(width: 28, height: 24).contentShape(.rect)
            }
            .labelStyle(.iconOnly)
            .ledgerGhostButton(compact: true)
            .help("Open this folder")
            .opacity(entry.isDir ? 1 : 0).disabled(!entry.isDir)
        }
        .padding(.vertical, 4)
    }
}
