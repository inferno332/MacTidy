// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt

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
                    Text(title).figure(title).lineLimit(1)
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

/// What a page shows before it has data: the page's object, one line, and the action.
struct PageStart<Actions: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        StartPanel(title: title, detail: message) {
            CornerScene(page.artObject, pose: page.startPose).frame(maxWidth: 560).frame(height: 190).sceneSurface()
        } actions: {
            actions
        }
    }
}

/// A centred start or empty state: an illustration, a line in the display face, a detail and actions.
struct StartPanel<Art: View, Actions: View, Note: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let art: Art
    @ViewBuilder let actions: Actions
    @ViewBuilder var note: Note

    var body: some View {
        VStack(spacing: 10) {
            art.padding(.bottom, 6)
            Text(title).font(.title2.weight(.bold)).fontDesign(.rounded).multilineTextAlignment(.center)
            if let detail {
                Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 440)
            }
            // At its own width: long button titles are not cut.
            HStack(spacing: 8) { actions }.controlSize(.large).fixedSize().padding(.top, 6)
            note
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension StartPanel where Note == EmptyView {
    init(title: String, detail: String? = nil, @ViewBuilder art: () -> Art, @ViewBuilder actions: () -> Actions) {
        self.init(title: title, detail: detail, art: art, actions: actions, note: { EmptyView() })
    }
}

private struct LedgerActionButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Surface.page(scheme))
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(Surface.ink(scheme).opacity(configuration.isPressed ? 0.78 : 1.0))
    }
}

extension View {
    /// The main button of a start page: sharp flat Editorial Ledger ink block, and Return presses it.
    func startAction() -> some View { buttonStyle(LedgerActionButtonStyle()).keyboardShortcut(.defaultAction) }
}

/// What a page shows while it works: Roly at work with the real step underneath.
/// With Reduce Motion Roly holds still and the system spinner shows the work instead.
struct PageProgress: View {
    let message: String
    var cancel: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            RolyView(.working).frame(width: 200, height: 146)
            HStack(spacing: 8) {
                if reduceMotion { ProgressView().controlSize(.small) }
                Text(message).foregroundStyle(.secondary)
            }
            if let cancel { Button("Stop", action: cancel).keyboardShortcut(.cancelAction) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
