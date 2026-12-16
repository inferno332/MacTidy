// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct MaintenanceRow: View {
    let task: MaintenanceTask
    let outcome: MaintenanceModel.Outcome?
    let lastRun: Date?
    let run: () -> Void
    @State private var isAsking = false

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: task.symbol, color: .pink, size: 36)
            VStack(alignment: .leading) {
                Text(task.title).font(.headline)
                Text(task.note).font(.callout).foregroundStyle(.secondary)
                if let lastRun {
                    Text("Last run \(lastRun.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.secondary)
                }
                if case let .failed(details) = outcome { failure(details) }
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
            if outcome == .wasNotRunning {
                Label {
                    Text("Was not running, nothing to do").foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "checkmark.circle").foregroundStyle(.secondary)
                }
            }
            if let command = task.adminCommand {
                Button("Copy Command", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(command, forType: .string)
                }
                .help("Copy the command that restarts the resolver. Run it in Terminal.")
            }
            Button("Run") { if task.needsConfirmation { isAsking = true } else { run() } }
                .disabled(outcome == .running)
                .accessibilityLabel("Run \(task.title)")
        }
        .padding(.vertical, 8)
        .confirmationDialog(task.title, isPresented: $isAsking) {
            Button("Run", action: run)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(task.note)
        }
    }

    private func failure(_ details: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ErrorBanner(message: String(localized: "Could not complete this task right now."))
            DisclosureGroup("Details") {
                Text(details).font(.caption).textSelection(.enabled)
            }
        }
        .font(.callout)
    }
}
