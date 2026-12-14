// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct AppRow: View {
    let app: InstalledApp
    let size: Int64?

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: app.url, fallback: "app")
            VStack(alignment: .leading) {
                Text(app.name).lineLimit(1)
                HStack(spacing: 4) {
                    Text(app.version)
                    if let used = app.lastUsed {
                        Text("· opened \(used, format: .relative(presentation: .named))")
                    } else {
                        Text("· last use unknown")
                    }
                }
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if let size { Text(bytes(size)).monospacedDigit().foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([app.url]) }
        }
    }
}
