// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct MaintenanceRow: View {
    let task: MaintenanceTask
    let outcome: MaintenanceModel.Outcome?
    let run: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: task.symbol, color: .pink, size: 36)
            VStack(alignment: .leading) {
                Text(task.title).font(.headline)
                Text(task.note).font(.callout).foregroundStyle(.secondary)
                if case let .failed(message) = outcome { ErrorBanner(message: message).font(.callout) }
            }
            Spacer()
            if outcome == .running { ProgressView().controlSize(.small) }
            if outcome == .done {
                Label {
                    Text("Done").foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
            }
            Button("Run", action: run)
                .disabled(outcome == .running)
                .accessibilityLabel("Run \(task.title)")
        }
        .padding(.vertical, 8)
    }
}
