// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The bottom bar of every page that removes files. Nothing moves until the
/// user confirms the count and size shown here.
struct TrashBar: View {
    let count: Int
    let size: Int64
    let isWorking: Bool
    let question: String
    let action: () async -> Void
    @State private var isConfirming = false

    var body: some View {
        HStack {
            Text(count == 0 ? "Nothing selected" : "\(count) items selected, \(bytes(size))")
                .monospacedDigit()
                .foregroundStyle(count == 0 ? .secondary : .primary)
            Spacer()
            if isWorking { ProgressView().controlSize(.small) }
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
            Button("Move \(count) Items to Trash", role: .destructive) { Task { await action() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(bytes(size)) in total. You can restore them in History until you empty the Trash.")
        }
    }
}
