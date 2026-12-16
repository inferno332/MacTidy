// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The top of a page: what it found, and the main action.
struct PageHeader<Actions: View, Content: View>: View {
    let title: String
    let message: String
    @ViewBuilder let actions: Actions
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title.weight(.semibold)).monospacedDigit().lineLimit(1)
                    Text(message).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                actions
            }
            content
        }
    }
}

extension PageHeader where Content == EmptyView {
    init(title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.init(title: title, message: message, actions: actions) { EmptyView() }
    }
}

/// What a page shows before it has data.
struct PageStart<Actions: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        ContentUnavailableView {
            Label { Text(title) } icon: { Image(systemName: page.symbol).foregroundStyle(page.color) }
        } description: {
            Text(message).frame(maxWidth: 420)
        } actions: {
            // At its own width: the system view would cut long button titles.
            HStack(spacing: 8) { actions }.controlSize(.large).fixedSize()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// The main button of a start page: highlighted, and Return presses it.
    func startAction() -> some View { buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }
}

/// What a page shows while it works.
struct PageProgress: View {
    let message: String
    var cancel: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text(message).foregroundStyle(.secondary)
            if let cancel { Button("Stop", action: cancel).keyboardShortcut(.cancelAction) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
