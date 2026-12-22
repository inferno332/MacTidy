// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Says which operations wait for the one that is running, and lets the user drop them.
struct WaitingNotice: View {
    private let gate = OperationGate.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let current = gate.current, !gate.waiting.isEmpty {
            VStack(spacing: 8) {
                ForEach(gate.waiting) { operation in
                    HStack {
                        Label("“\(operation.title)” starts when “\(current)” is done.", systemImage: "hourglass")
                            .foregroundStyle(Surface.ink(scheme))
                            .lineLimit(1)
                        Spacer()
                        Button("Cancel") { gate.cancel(operation.id) }.ledgerButton()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.black.opacity(scheme == .dark ? 0.16 : 0.032))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Surface.edge(scheme)).frame(height: 1)
            }
        }
    }
}
