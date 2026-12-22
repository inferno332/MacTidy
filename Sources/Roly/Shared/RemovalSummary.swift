// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

/// Says what was moved, and lists everything that was not.
struct RemovalSummary: View {
    let result: RemovalResult
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        let accent = result.moved.isEmpty ? Surface.warn(scheme) : Surface.ok(scheme)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: result.moved.isEmpty ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
                Text("Moved \(result.moved.count) items (\(bytes(result.movedSize))) to the Trash")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)
                Spacer()
                Button("Open Trash", action: openTrash)
                    .ledgerButton()
                Button("Hide", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Hide this message")
            }
            if !result.moved.isEmpty {
                Text("Disk space is freed only after you empty the Trash. To get items back, open History.")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
            }
            if !result.failures.isEmpty { RemovalFailures(failures: result.failures) }
        }
        .padding(14)
        .background {
            ZStack(alignment: .top) {
                shape.fill(Surface.rim(scheme)).offset(y: 1)
                shape.fill(Surface.card(scheme))
                Rectangle().fill(accent).frame(height: 2).clipShape(shape)
            }
        }
        .overlay { shape.strokeBorder(Surface.edge(scheme), lineWidth: 1) }
    }

    private func openTrash() {
        NSWorkspace.shared.open(URL.homeDirectory.appending(path: ".Trash"))
    }
}
