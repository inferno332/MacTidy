// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Flat sharp-cornered secondary button matching the Editorial Ledger chrome
/// (replaces stiff default blue/translucent macOS button pills).
struct LedgerOutlineButtonStyle: ButtonStyle {
    var compact: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let ink = Surface.ink(scheme)
        let rule = Surface.strongEdge(scheme)
        configuration.label
            .font(.system(size: compact ? 11.5 : 12.5, weight: .semibold))
            .foregroundStyle(ink.opacity(isEnabled ? 1.0 : 0.45))
            .padding(.horizontal, compact ? 10 : 14)
            .padding(.vertical, compact ? 5 : 8)
            .background {
                if configuration.isPressed {
                    ink.opacity(0.14)
                } else if isHovered && isEnabled {
                    ink.opacity(0.07)
                } else {
                    Surface.card(scheme)
                }
            }
            .overlay {
                Rectangle()
                    .strokeBorder(rule.opacity(isEnabled ? 0.72 : 0.25), lineWidth: 1)
            }
            .onHover { isHovered = $0 }
    }
}

/// Editorial uppercase monospace section header with a crisp 1.5 pt bottom ink rule.
struct LedgerSectionHeader: View {
    let title: String
    var detail: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(Surface.ink(scheme))
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Surface.muted(scheme))
            }
        }
        .padding(.bottom, 7)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
        }
    }
}

/// Constrains wide functional list pages into a calm, balanced editorial reading column.
struct LedgerColumn<Content: View>: View {
    var maxWidth: CGFloat = 960
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: maxWidth, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

extension View {
    /// Applies the flat Editorial Ledger outline style to buttons, menus and links.
    func ledgerButton(compact: Bool = true) -> some View {
        buttonStyle(LedgerOutlineButtonStyle(compact: compact))
    }
}
