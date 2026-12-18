// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Says what was moved, and lists everything that was not.
struct RemovalSummary: View {
    let result: RemovalResult
    let dismiss: () -> Void
    /// Turns true once shown, so the check gives one small bounce: the reward for cleaning.
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Moved \(result.moved.count) items (\(bytes(result.movedSize))) to the Trash",
                      systemImage: result.moved.isEmpty ? "xmark.circle" : "checkmark.circle.fill")
                    .symbolEffect(.bounce, value: isShown && !reduceMotion && !result.moved.isEmpty)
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
        .onAppear { isShown = true }
    }

    private func openTrash() {
        NSWorkspace.shared.open(URL.homeDirectory.appending(path: ".Trash"))
    }
}
