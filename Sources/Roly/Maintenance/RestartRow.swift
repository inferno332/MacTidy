// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// The tasks that restart a stuck part of macOS, in one menu instead of six rows.
struct RestartRow: View {
    let model: MaintenanceModel
    @State private var last: MaintenanceTask?
    @State private var asking: MaintenanceTask?
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    private let tasks = MaintenanceTask.allCases.filter(\.isRestart)

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            RowSymbol(name: "arrow.clockwise", color: .softTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text("Restart a stuck part of macOS")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)
                Text(status)
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let last, model.outcomes[last] == .running { ProgressView().controlSize(.small) }
            LedgerMenuButton(title: String(localized: "Restart")) {
                ForEach(tasks) { task in
                    Button(task.title) { if task.needsConfirmation { asking = task } else { run(task) } }
                        .help(task.note)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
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
