// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The band at the top of a page: what it found, and the main action.
struct PageHero<Actions: View, Content: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                IconTile(symbol: page.symbol, color: page.color, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.title, design: .rounded, weight: .semibold)).monospacedDigit().lineLimit(1)
                    Text(message).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                HStack(spacing: 8) { actions }.controlSize(.large)
            }
            content
        }
        .padding(20)
        .background(HeroBackground(color: page.color))
    }
}

extension PageHero where Content == EmptyView {
    init(page: Page, title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.init(page: page, title: title, message: message, actions: actions) { EmptyView() }
    }
}

struct HeroBackground: View {
    let color: Color
    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.26), color.opacity(0.07)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

/// What a page shows before it has data.
struct PageStart<Actions: View>: View {
    let page: Page
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 20) {
            IconTile(symbol: page.symbol, color: page.color, size: 96)
                .shadow(color: page.color.opacity(0.5), radius: 36)
            VStack(spacing: 6) {
                Text(title).font(.system(.title, design: .rounded, weight: .semibold))
                Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420)
            }
            HStack(spacing: 8) { actions }.controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RadialGradient(colors: [page.color.opacity(0.14), .clear], center: .center, startRadius: 0, endRadius: 420))
    }
}

extension View {
    /// The main button of a start page: highlighted, and Return presses it.
    func startAction() -> some View { buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction) }
}

/// What a page shows while it works.
struct PageProgress: View {
    let page: Page
    let message: String
    var cancel: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle().stroke(page.color.opacity(0.15), lineWidth: 5)
                Circle().trim(from: 0, to: 0.28)
                    .stroke(page.color.gradient, style: .init(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(isTurning ? 360 : 0))
                    .animation(reduceMotion ? nil : .linear(duration: 1.4).repeatForever(autoreverses: false), value: isTurning)
                IconTile(symbol: page.symbol, color: page.color, size: 64)
            }
            .frame(width: 128, height: 128)
            Text(message).foregroundStyle(.secondary)
            if let cancel { Button("Stop", action: cancel).keyboardShortcut(.cancelAction) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { isTurning = true }
    }
}
