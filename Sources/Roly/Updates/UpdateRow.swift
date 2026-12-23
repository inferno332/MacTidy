// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct UpdateRow: View {
    let update: AppUpdate
    let progress: UpdatesModel.Progress?
    let isBusy: Bool
    let skipVersion: () -> Void
    let ignoreApp: () -> Void
    let apply: () -> Void
    @State private var isHovered = false
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            AppIcon(url: update.app, fallback: fallback, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(update.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(verbatim: "\(update.current) → \(update.latest)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Page.updates.accent(scheme))
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(Surface.tintWash(Page.updates.accent(scheme), scheme), in: RoundedRectangle(cornerRadius: Radius.badge, style: .continuous))
                    Text(sourceName)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                }
                .lineLimit(1)
                if case let .failed(failure) = progress { UpdateFailureNote(failure: failure) }
            }
            Spacer(minLength: 12)
            status
            Menu { menu } label: { Image(systemName: "ellipsis").frame(width: 22, height: 22).contentShape(.rect) }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .foregroundStyle(muted)
                // Skipping an update that is running or done would only hide what happened.
                .disabled(!canSkip)
                .opacity(canSkip ? 1 : 0)
                .accessibilityLabel("Actions for \(update.name)")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.leading, 62).padding(.trailing, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .contextMenu { if canSkip { menu } }
    }

    private var canSkip: Bool {
        switch progress {
        case nil, .failed: true
        case .queued, .updating, .updated: false
        }
    }

    @ViewBuilder private var menu: some View {
        Button("Skip Version \(update.latest)", action: skipVersion)
        Button("Ignore Updates for This App", action: ignoreApp)
    }

    @ViewBuilder private var status: some View {
        let ok = Surface.ok(scheme)
        let muted = Surface.muted(scheme)

        switch progress {
        case .queued:
            Text("Waiting")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(muted)
        case .updating:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Updating…")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
            }
        case .updated:
            HStack(spacing: 5) {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(ok)
                Text("Updated")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ok)
            }
        case .failed:
            Button("Retry", action: apply).ledgerButton().disabled(isBusy)
        case nil:
            HStack(spacing: 8) {
                if let notes = update.notes {
                    Button("What's New") { openURL(notes) }
                        .buttonStyle(.borderless)
                        .underline()
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(muted)
                        .help(notes.absoluteString)
                        .accessibilityLabel("What's new in \(update.name)")
                }
                if isAutomatic {
                    Button(actionName, action: apply)
                        .ledgerButton()
                        .disabled(isBusy)
                        .frame(minWidth: 124, alignment: .trailing)
                } else {
                    Button(action: apply) {
                        HStack(spacing: 4) {
                            Text(actionName)
                            Text(verbatim: "↗")
                        }
                    }
                    .ledgerGhostButton(compact: true)
                    .disabled(isBusy)
                    .frame(minWidth: 124, alignment: .trailing)
                }
            }
        }
    }

    private var isAutomatic: Bool {
        if case .homebrew = update.source { return true }
        return false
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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(failure.summary)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Surface.warn(scheme))
            }
            .font(.system(size: 12))
            if failure.command != nil || !failure.details.isEmpty {
                DisclosureGroup("Details") {
                    VStack(alignment: .leading, spacing: 6) {
                        if !failure.details.isEmpty { Text(failure.details).font(.caption).textSelection(.enabled) }
                        if let command = failure.command { CopyCommandButton(command: command) }
                    }
                }
                .font(.system(size: 12))
            }
        }
        .padding(.top, 4)
    }
}
