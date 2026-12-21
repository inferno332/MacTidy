// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

extension EnvironmentValues {
    /// The surface of the page on screen, so cards and bars can match it.
    @Entry var paper: Color = .clear
    /// The page's own colour, for the few marks that belong to the page: progress and success.
    @Entry var pageTint: Color = .brand
}

/// Editorial Ledger (Direction 1) archival palette inspired by raw print & Beboldr:
/// warm newsprint beige in light mode, matte charcoal ink in dark mode (zero blue SaaS cast).
enum Surface {
    static func page(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.098, green: 0.094, blue: 0.086) : Color(red: 0.910, green: 0.882, blue: 0.827)
    }

    static func tabRail(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.055, green: 0.051, blue: 0.047) : Color(red: 0.867, green: 0.835, blue: 0.769)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.125, green: 0.118, blue: 0.106) : Color(red: 0.925, green: 0.902, blue: 0.855)
    }

    static func ink(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.929, green: 0.906, blue: 0.855) : Color(red: 0.106, green: 0.094, blue: 0.082)
    }

    static func muted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.620, green: 0.588, blue: 0.537) : Color(red: 0.361, green: 0.333, blue: 0.294)
    }

    static func edge(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.17 : 0.22)
    }

    static func strongEdge(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.62 : 0.88)
    }

    static func warn(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.816, green: 0.396, blue: 0.306) : Color(red: 0.722, green: 0.259, blue: 0.173)
    }

    static func warnText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.078, green: 0.071, blue: 0.063) : Color(red: 0.969, green: 0.945, blue: 0.894)
    }

    static func ok(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.471, green: 0.722, blue: 0.600) : Color(red: 0.184, green: 0.431, blue: 0.322)
    }
}

/// Flat matte archival paper backing — crisp, zero-noise, and zero per-frame Canvas overhead.
struct DotGridBackdrop: View {
    var spacing: CGFloat = 18
    var opacityScale: Double = 1.0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Surface.page(scheme)
            .ignoresSafeArea()
    }
}

/// A flat print-sheet container: solid matte paper fill, sharp 0–2 pt corners, crisp 1 pt ink rule,
/// and an optional flat 2 pt warning top rule. No drop shadow, glow, or corner-tick clutter.
private struct CardSurface: ViewModifier {
    let radius: CGFloat
    let accent: Color?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(radius, 2), style: .continuous)
        let border = accent ?? Surface.edge(scheme)
        content.background {
            ZStack(alignment: .top) {
                shape.fill(Surface.card(scheme))
                shape.strokeBorder(border.opacity(accent != nil ? 0.85 : 1.0), lineWidth: 1)
                if let accent {
                    Rectangle().fill(accent).frame(height: 2).clipShape(shape)
                }
            }
        }
    }
}

/// A scene laid into the page: crisp sharp-cornered ink frame, no blur or shadow.
private struct SceneSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .clipped()
            .overlay { Rectangle().strokeBorder(Surface.strongEdge(scheme), lineWidth: 1.2) }
    }
}

extension View {
    /// Frames an illustrated scene on the page.
    func sceneSurface() -> some View { modifier(SceneSurface()) }

    /// Lays the view on an archival index card.
    func paperSheet(radius: CGFloat = 6, accent: Color? = nil) -> some View { modifier(CardSurface(radius: radius, accent: accent)) }

    func cardBackground(accent: Color? = nil) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).paperSheet(accent: accent)
    }
}
