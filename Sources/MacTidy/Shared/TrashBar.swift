// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The bottom bar of every page that removes files. Nothing moves until the
/// user confirms the count and size shown here.
struct TrashBar: View {
    let count: Int
    let size: Int64
    let isWorking: Bool
    let question: String
    /// Added to the confirmation.
    var warning: String?
    /// Free space now. Adds what it grows to once the Trash is empty.
    var freeSpace: Int64?
    /// Open apps that are asked to quit before their files move.
    var quitting: [String] = []
    /// Lets the user look at, and drop, what is selected before moving it.
    var review: (() -> Void)?
    let action: () async -> Void
    @State private var isConfirming = false

    var body: some View {
        HStack {
            Text(count == 0 ? "Nothing selected" : "\(count) items selected, \(bytes(size))")
                .monospacedDigit()
                .foregroundStyle(count == 0 ? .secondary : .primary)
            Spacer()
            if isWorking { ProgressView().controlSize(.small) }
            if let review { Button("Review…", action: review).disabled(count == 0) }
            Button("Move to Trash…", systemImage: "trash") { isConfirming = true }
                .buttonStyle(.borderedProminent)
                .help("Review, then move the selected items to the Trash (⌘⌫)")
                .disabled(count == 0 || isWorking)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
        .focusedSceneValue(\.trash, PageCommand(title: String(localized: "Move to Trash…"), isEnabled: count > 0 && !isWorking) {
            isConfirming = true
        })
        .confirmationDialog(question, isPresented: $isConfirming) {
            Button(confirmTitle, role: .destructive) { Task { await action() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private var confirmTitle: LocalizedStringKey {
        quitting.isEmpty ? "Move \(count) Items to Trash" : "Quit and Move \(count) Items to Trash"
    }

    private var message: String {
        var lines = [String(localized: "\(bytes(size)) in total. You can restore them in History until you empty the Trash.")]
        if let freeSpace { lines.append(String(localized: "About \(bytes(freeSpace + size)) will be free after you empty the Trash.")) }
        if let warning { lines.insert(warning, at: 0) }
        if !quitting.isEmpty {
            lines.insert(String(localized: "Open apps are asked to quit first, and may ask you to save changes: \(quitting.formatted(.list(type: .and)))."), at: 0)
        }
        return lines.joined(separator: "\n")
    }
}
