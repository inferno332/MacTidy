// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct UpdateRow: View {
    let update: AppUpdate
    let isUpgrading: Bool
    let ignore: () -> Void
    let apply: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: update.app, fallback: fallback)
            VStack(alignment: .leading) {
                Text(update.name)
                Text("\(update.current) → \(update.latest) · \(sourceName)")
                    .monospacedDigit().lineLimit(1).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if isUpgrading { ProgressView().controlSize(.small) }
            if let notes = update.notes {
                Button("What's New") { openURL(notes) }
                    .buttonStyle(.borderless)
                    .help(notes.absoluteString)
                    .accessibilityLabel("What's new in \(update.name)")
            }
            Button(actionName, action: apply)
        }
        .padding(.vertical, 4)
        .contextMenu { Button("Skip This Update", action: ignore) }
    }

    private var fallback: String {
        if case .homebrew(_, false) = update.source { "terminal" } else { "app.dashed" }
    }

    private var sourceName: String {
        switch update.source {
        case .homebrew: "Homebrew"
        case .appStore: "App Store"
        case .sparkle: String(localized: "Updates in the app")
        }
    }

    private var actionName: String {
        switch update.source {
        case .homebrew: String(localized: "Update")
        case .appStore: String(localized: "Open App Store")
        case .sparkle: String(localized: "Open App")
        }
    }
}
