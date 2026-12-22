// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

extension EnvironmentValues {
    /// The surface of the page on screen, so cards and bars can match it.
    @Entry var paper: Color = .clear
    /// The page's own colour, for the few marks that belong to the page: progress and success.
    @Entry var pageTint: Color = .brand
}

/// Warm Tactile Studio Paper corner tokens — soft print-sheet radii with zero glass/glow slop.
enum Radius {
    static let badge: CGFloat = 3.5
    static let control: CGFloat = 5
    static let card: CGFloat = 8
    static let tab: CGFloat = 6
}

/// Warm archival studio cotton paper palette: 300gsm cold-press cotton (#ECE6DA) in light mode,
/// matte Charcoal Cotton Rag (#22201D) in dark mode — calibrated 1:1 to `CottonStudioArt` margins.
enum Surface {
    static func page(_ scheme: ColorScheme) -> Color {
        CottonStudioArt.paperColor(scheme)
    }

    static func tabRail(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.102, green: 0.096, blue: 0.088, opacity: 1)
            : Color(.sRGB, red: 0.882, green: 0.858, blue: 0.808, opacity: 1)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.165, green: 0.156, blue: 0.143, opacity: 1)
            : Color(.sRGB, red: 0.962, green: 0.945, blue: 0.908, opacity: 1)
    }

    static func ink(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.945, green: 0.922, blue: 0.875, opacity: 1)
            : Color(.sRGB, red: 0.114, green: 0.098, blue: 0.084, opacity: 1)
    }

    static func muted(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(.sRGB, red: 0.645, green: 0.615, blue: 0.565, opacity: 1)
            : Color(.sRGB, red: 0.376, green: 0.348, blue: 0.304, opacity: 1)
    }

    static func hairline(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.10 : 0.095)
    }

    static func edge(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.13 : 0.12)
    }

    static func strongEdge(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.26 : 0.30)
    }

    static func rim(_ scheme: ColorScheme) -> Color {
        ink(scheme).opacity(scheme == .dark ? 0.24 : 0.07)
    }

    static func tintWash(_ color: Color, _ scheme: ColorScheme) -> Color {
        color.opacity(scheme == .dark ? 0.16 : 0.11)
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

/// Continuous photographic cotton / Charcoal Rag paper backing — zero color-space seam across panes.
struct DotGridBackdrop: View {
    var spacing: CGFloat = 18
    var opacityScale: Double = 1.0

    var body: some View {
        CottonPaperFill()
            .ignoresSafeArea()
    }
}

/// A warm tactile print-sheet container: solid matte paper fill, continuous rounded corners,
/// crisp 1 pt ink border, subtle 1 pt hard bottom press rim, and an optional 2 pt top accent bar.
private struct CardSurface: ViewModifier {
    let radius: CGFloat
    let accent: Color?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border = accent ?? Surface.hairline(scheme)
        content.background {
            ZStack(alignment: .top) {
                shape.fill(Surface.rim(scheme)).offset(y: 1)
                shape.fill(Surface.card(scheme))
                shape.strokeBorder(border.opacity(accent != nil ? 0.85 : 1.0), lineWidth: 1)
                if let accent {
                    Rectangle().fill(accent).frame(height: 2).clipShape(shape)
                }
            }
        }
    }
}

/// A scene laid into the page: crisp softly rounded ink frame, no blur or shadow.
private struct SceneSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        content
            .clipShape(shape)
            .overlay { shape.strokeBorder(Surface.strongEdge(scheme), lineWidth: 1.2) }
    }
}

extension View {
    /// Applies the unified photographic cold-press cotton / Charcoal Rag sheet across auxiliary windows and sheets.
    func cottonSheetBackground() -> some View {
        background { CottonPaperFill().ignoresSafeArea() }
    }

    /// Frames an illustrated scene on the page.
    func sceneSurface() -> some View { modifier(SceneSurface()) }

    /// Lays the view on an archival index card.
    func paperSheet(radius: CGFloat = Radius.card, accent: Color? = nil) -> some View { modifier(CardSurface(radius: radius, accent: accent)) }

    func cardBackground(accent: Color? = nil) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).paperSheet(accent: accent)
    }
}
