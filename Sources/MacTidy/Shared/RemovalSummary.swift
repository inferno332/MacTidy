// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyArt
import TidyCore

/// Says what was moved, and lists everything that was not.
struct RemovalSummary: View {
    let result: RemovalResult
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Roly cheers when something moved and worries when nothing could.
                RolyView(result.moved.isEmpty ? .worried : .celebrating).frame(width: 66, height: 48)
                Text("Moved \(result.moved.count) items (\(bytes(result.movedSize))) to the Trash").fontWeight(.semibold)
                Spacer()
                Button("Open Trash", action: openTrash)
                Button("Hide", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly).buttonStyle(.borderless).help("Hide this message")
            }
            if !result.moved.isEmpty {
                Text("Disk space is freed only after you empty the Trash. To get items back, open History.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !result.failures.isEmpty { RemovalFailures(failures: result.failures) }
        }
        .padding(16)
        .paperSheet()
    }

    private func openTrash() {
        NSWorkspace.shared.open(URL.homeDirectory.appending(path: ".Trash"))
    }
}
