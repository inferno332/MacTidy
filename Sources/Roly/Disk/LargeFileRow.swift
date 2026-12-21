// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct LargeFileRow: View {
    let entry: DiskReport.Entry
    let lastUsed: Date?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            AppIcon(url: URL(filePath: entry.path), fallback: "doc", size: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name).foregroundStyle(ink).lineLimit(1).truncationMode(.middle)
                Text(((entry.path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                    .font(.caption.monospaced()).foregroundStyle(muted).lineLimit(1).truncationMode(.head)
            }
            Spacer()
            if FileUsage.isUnused(lastUsed: lastUsed) {
                Label("Unused", systemImage: "clock.badge.exclamationmark").font(.caption).foregroundStyle(Surface.warn(scheme))
                    .help("Not opened or changed for over a year")
            }
            if let lastUsed {
                Text(lastUsed, format: .relative(presentation: .named)).font(.callout).foregroundStyle(muted)
            }
            Text(bytes(entry.size)).foregroundStyle(ink).monospacedDigit().frame(width: 90, alignment: .trailing)
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.clear)
    }
}
