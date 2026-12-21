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

/// Full-bleed Editorial Broadsheet start or empty state: no floating box or white-scrap artwork.
struct PageStart<Actions: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let strongRule = Surface.strongEdge(scheme)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 32) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        PixelBadgeView(icon: page.artObject)
                            .frame(width: 16, height: 16)
                        Text(page.title.uppercased())
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(muted)
                    }

                    Text(title)
                        .font(.system(size: 30, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)

                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(muted)
                        .frame(maxWidth: 480, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    HStack(spacing: 10) { actions }
                        .padding(.top, 20)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RolyView(page.startPose, animates: false)
                    .frame(width: 148, height: 112)
                    .padding(.trailing, 12)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 32)
            .overlay(alignment: .bottom) {
                Rectangle().fill(strongRule).frame(height: 1.5)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// A centred start or empty state: an illustration, a heavy display title, a detail and actions.
struct StartPanel<Art: View, Actions: View, Note: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let art: Art
    @ViewBuilder let actions: Actions
    @ViewBuilder var note: Note
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 10) {
            art.padding(.bottom, 6)
            Text(title)
                .font(.system(size: 24, weight: .heavy))
                .tracking(-0.5)
                .foregroundStyle(Surface.ink(scheme))
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Surface.muted(scheme))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 440)
            }
            // At its own width: long button titles are not cut.
            HStack(spacing: 8) { actions }.fixedSize().padding(.top, 6)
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

extension View {
    /// The main button of a start page: sharp flat Editorial Broadsheet ink block, and Return presses it.
    func startAction() -> some View { buttonStyle(LedgerPrimaryButtonStyle(compact: false)).keyboardShortcut(.defaultAction) }
}

/// What a page shows while it works: Roly at work with the real step underneath.
/// With Reduce Motion Roly holds still and the system spinner shows the work instead.
struct PageProgress: View {
    let message: String
    var cancel: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 14) {
            RolyView(.working).frame(width: 176, height: 128)
            HStack(spacing: 8) {
                if reduceMotion { ProgressView().controlSize(.small) }
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Surface.muted(scheme))
            }
            if let cancel { Button("Stop", action: cancel).ledgerButton().keyboardShortcut(.cancelAction) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
