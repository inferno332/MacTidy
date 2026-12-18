// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

extension EnvironmentValues {
    /// The surface of the page on screen, so cards and bars can match it.
    @Entry var paper: Color = .clear
    /// The page's own colour, for the few marks that belong to the page: progress and success.
    @Entry var pageTint: Color = .brand
}

/// The two product surfaces. They stay quiet so the illustrations carry the colour:
/// one warm neutral page for every page, and a slightly lighter card on it.
enum Surface {
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.115, green: 0.11, blue: 0.13) : Color(red: 0.968, green: 0.957, blue: 0.934)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.155, green: 0.15, blue: 0.175) : Color(red: 1, green: 0.995, blue: 0.985)
    }

    static func edge(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white.opacity(0.09) : Color(red: 0.11, green: 0.1, blue: 0.13).opacity(0.12)
    }
}

/// A card: a lighter surface with a hairline edge and no shadow. Depth belongs to the art.
private struct CardSurface: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            shape.fill(Surface.card(scheme)).overlay { shape.strokeBorder(Surface.edge(scheme), lineWidth: 1) }
        }
    }
}

extension View {
    /// Lays the view on a card.
    func paperSheet(radius: CGFloat = 10) -> some View { modifier(CardSurface(radius: radius)) }

    func cardBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).paperSheet()
    }
}
