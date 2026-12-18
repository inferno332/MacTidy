// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The tasks that restart a stuck part of macOS, in one menu instead of six rows.
struct RestartRow: View {
    let model: MaintenanceModel
    @State private var last: MaintenanceTask?
    @State private var asking: MaintenanceTask?

    private let tasks = MaintenanceTask.allCases.filter(\.isRestart)

    var body: some View {
        HStack(spacing: 12) {
            RowSymbol(name: "arrow.clockwise", color: .softTeal)
            VStack(alignment: .leading) {
                Text("Restart a stuck part of macOS").font(.headline)
                Text(status).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if let last, model.outcomes[last] == .running { ProgressView().controlSize(.small) }
            Menu("Restart") {
                ForEach(tasks) { task in
                    Button(task.title) { if task.needsConfirmation { asking = task } else { run(task) } }
                        .help(task.note)
                }
            }
            .fixedSize()
        }
        .padding(.vertical, 4)
        .confirmationDialog(asking?.title ?? "", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            presenting: asking) { task in
            Button("Run") { run(task) }
            Button("Cancel", role: .cancel) {}
        } message: { task in
            Text(task.note)
        }
    }

    private var status: String {
        guard let last else { return String(localized: "Finder, the Dock, Control Center, notifications, the clipboard or the input menu.") }
        switch model.outcomes[last] {
        case .done?: return String(localized: "\(last.title): done.")
        case .wasNotRunning?: return String(localized: "\(last.title): was not running, nothing to do.")
        case let .failed(details)?: return String(localized: "\(last.title): could not complete. \(details)")
        case .running?, nil: return last.title
        }
    }

    private func run(_ task: MaintenanceTask) {
        last = task
        Task { await model.run(task) }
    }
}
