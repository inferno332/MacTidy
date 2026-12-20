// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct UpdateRow: View {
    let update: AppUpdate
    let progress: UpdatesModel.Progress?
    let isBusy: Bool
    let skipVersion: () -> Void
    let ignoreApp: () -> Void
    let apply: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: update.app, fallback: fallback)
            VStack(alignment: .leading) {
                Text(update.name)
                Text("\(update.current) → \(update.latest) · \(sourceName)")
                    .monospacedDigit().lineLimit(1).font(.callout).foregroundStyle(.secondary)
                if case let .failed(failure) = progress { UpdateFailureNote(failure: failure) }
            }
            Spacer()
            status
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Skip Version \(update.latest)", action: skipVersion)
            Button("Ignore Updates for This App", action: ignoreApp)
        }
    }

    @ViewBuilder private var status: some View {
        switch progress {
        case .queued:
            Text("Waiting").foregroundStyle(.secondary)
        case .updating:
            ProgressView().controlSize(.small)
            Text("Updating…").foregroundStyle(.secondary)
        case .updated:
            Label {
                Text("Updated").foregroundStyle(.secondary)
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        case .failed:
            Button("Retry", action: apply).ledgerButton().disabled(isBusy)
        case nil:
            if let notes = update.notes {
                Button("What's New") { openURL(notes) }
                    .buttonStyle(.borderless)
                    .underline()
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .help(notes.absoluteString)
                    .accessibilityLabel("What's new in \(update.name)")
            }
            Button(actionName, action: apply).ledgerButton().disabled(isBusy)
        }
    }

    private var fallback: String {
        if case .homebrew(_, false) = update.source { "terminal" } else { "app.dashed" }
    }

    private var sourceName: String {
        switch update.source {
        case .homebrew: "Homebrew"
        case .appStore: "App Store"
        case .sparkle, .electron: String(localized: "Updates in the app")
        }
    }

    private var actionName: String {
        switch update.source {
        case .homebrew: String(localized: "Update")
        case .appStore: String(localized: "Open App Store")
        case .sparkle, .electron: String(localized: "Open App")
        }
    }
}

/// Why an update failed, in one sentence, with the full text on request.
struct UpdateFailureNote: View {
    let failure: UpdateFailure

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(failure.summary)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .font(.callout)
            if failure.command != nil || !failure.details.isEmpty {
                DisclosureGroup("Details") {
                    VStack(alignment: .leading, spacing: 6) {
                        if !failure.details.isEmpty { Text(failure.details).font(.caption).textSelection(.enabled) }
                        if let command = failure.command { Button("Copy Command") { Clipboard.copy(command) }.controlSize(.small) }
                    }
                }
                .font(.callout)
            }
        }
    }
}
