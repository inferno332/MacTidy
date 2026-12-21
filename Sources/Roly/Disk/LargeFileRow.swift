// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct LargeFileRow: View {
    let entry: DiskReport.Entry
    let lastUsed: Date?

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: URL(filePath: entry.path), fallback: "doc", size: 24)
            VStack(alignment: .leading) {
                Text(entry.name).lineLimit(1).truncationMode(.middle)
                Text(((entry.path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
            }
            Spacer()
            if FileUsage.isUnused(lastUsed: lastUsed) {
                Label("Unused", systemImage: "clock.badge.exclamationmark").font(.caption).foregroundStyle(.orange)
                    .help("Not opened or changed for over a year")
            }
            if let lastUsed {
                Text(lastUsed, format: .relative(presentation: .named)).font(.callout).foregroundStyle(.secondary)
            }
            Text(bytes(entry.size)).monospacedDigit().frame(width: 90, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }
}
