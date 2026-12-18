// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt

extension EnvironmentValues {
    /// The surface of the page on screen, so cards and bars can match it.
    @Entry var paper: Color = .clear
    /// The page's own colour, for the few marks that belong to the page: progress and success.
    @Entry var pageTint: Color = .brand
}

/// The two product surfaces. They stay quiet so the illustrations carry the colour:
/// warm cream paper in light mode, deep navy in dark, and a slightly lighter card on each.
enum Surface {
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.078, green: 0.09, blue: 0.165) : Color(red: 0.969, green: 0.941, blue: 0.886)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.11, green: 0.125, blue: 0.22) : Color(red: 1, green: 0.984, blue: 0.95)
    }

    static func edge(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white.opacity(0.09) : Color(red: 0.11, green: 0.1, blue: 0.13).opacity(0.12)
    }
}

/// A card in the illustrations' own line: a lighter surface, an ink edge and a hard shadow down
/// and to the right. On dark pages the edge is the sticker colour, so it still reads.
private struct CardSurface: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let dark = scheme == .dark
        content.background {
            ZStack {
                shape.fill(dark ? Color.black.opacity(0.55) : Ink.ink.opacity(0.85)).offset(x: 2, y: 2.5)
                shape.fill(Surface.card(scheme))
                shape.strokeBorder(dark ? Ink.cut : Ink.ink, lineWidth: 1.3)
            }
        }
    }
}

/// A scene laid into the page: clipped to a rounded frame with the same ink edge and hard shadow as a card.
private struct SceneSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let dark = scheme == .dark
        content
            .clipShape(shape)
            .overlay { shape.strokeBorder(dark ? Ink.cut : Ink.ink, lineWidth: 1.5) }
            .background { shape.fill(dark ? Color.black.opacity(0.55) : Ink.ink.opacity(0.85)).offset(x: 2.5, y: 3) }
    }
}

extension View {
    /// Frames an illustrated scene on the page.
    func sceneSurface() -> some View { modifier(SceneSurface()) }

    /// Lays the view on a card.
    func paperSheet(radius: CGFloat = 10) -> some View { modifier(CardSurface(radius: radius)) }

    func cardBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).paperSheet()
    }
}
