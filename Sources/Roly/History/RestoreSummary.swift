// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Says what was put back, and lists everything that stayed in the Trash.
struct RestoreSummary: View {
    let restored: [TrashedItem]
    let failures: [RemovalFailure]
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Restored \(restored.count) items", systemImage: restored.isEmpty ? "xmark.circle" : "checkmark.circle.fill")
                Spacer()
                if !restored.isEmpty {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(restored.map(\.original)) }
                }
                Button("Hide", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly).buttonStyle(.borderless).help("Hide this message")
            }
            if !failures.isEmpty {
                RemovalFailures(failures: failures, title: String(localized: "\(failures.count) items could not be restored"))
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }
}
