// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Copies a command for the user to run in Terminal, with brief confirmation feedback.
struct CopyCommandButton: View {
    let command: String
    var helpText: String? = nil
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            Clipboard.copy(command)
            copied = true
            resetTask?.cancel()
            resetTask = Task {
                try? await Task.sleep(for: .milliseconds(1500))
                if !Task.isCancelled { copied = false }
            }
        } label: {
            Label(
                copied ? String(localized: "Copied") : String(localized: "Copy Command"),
                systemImage: copied ? "checkmark" : "doc.on.doc"
            )
        }
        .ledgerButton()
        .help(helpText ?? command)
        .onDisappear { resetTask?.cancel() }
    }
}
