// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct MaintenanceRow: View {
    let task: MaintenanceTask
    let outcome: MaintenanceModel.Outcome?
    let lastRun: Date?
    let run: () -> Void
    @State private var isAsking = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let ok = Surface.ok(scheme)

        HStack(spacing: 12) {
            RowSymbol(name: task.symbol, color: .softTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)
                Text(task.note)
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 620, alignment: .leading)
                if let lastRun {
                    Text("Last run \(lastRun.formatted(.relative(presentation: .named)))")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(muted)
                        .padding(.top, 2)
                }
                if case let .failed(details) = outcome { failure(details) }
            }
            Spacer(minLength: 12)
            if outcome == .running { ProgressView().controlSize(.small) }
            if outcome == .done {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(ok)
                    Text("Done")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ok)
                }
            }
            if outcome == .wasNotRunning {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 11))
                        .foregroundStyle(muted)
                    Text("Was not running, nothing to do")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                }
            }
            if let command = task.adminCommand {
                CopyCommandButton(
                    command: command,
                    helpText: String(localized: "Copy the command that restarts the resolver. Run it in Terminal.")
                )
            }
            Button("Run") { if task.needsConfirmation { isAsking = true } else { run() } }
                .ledgerButton()
                .disabled(outcome == .running)
                .accessibilityLabel("Run \(task.title)")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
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
        .font(.system(size: 12))
        .padding(.top, 4)
    }
}
