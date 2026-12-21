// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Says what was put back, and lists everything that stayed in the Trash.
struct RestoreSummary: View {
    let restored: [TrashedItem]
    let failures: [RemovalFailure]
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let accent = failures.isEmpty ? Surface.ok(scheme) : Surface.warn(scheme)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Restored \(restored.count) items", systemImage: restored.isEmpty ? "xmark.circle" : "checkmark.circle.fill")
                    .foregroundStyle(Surface.ink(scheme))
                Spacer()
                if !restored.isEmpty {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(restored.map(\.original)) }
                        .ledgerButton()
                }
                Button("Hide", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Hide this message")
            }
            if !failures.isEmpty {
                RemovalFailures(failures: failures, title: String(localized: "\(failures.count) items could not be restored"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .paperSheet(accent: accent)
    }
}
