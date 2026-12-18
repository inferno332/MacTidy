// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

extension EnvironmentValues {
    /// The paper of the page on screen, so sheets and torn edges can be cut from it.
    @Entry var paper: Color = .clear
    /// The page's own colour, for the few marks that belong to the page: progress and success.
    @Entry var pageTint: Color = .brand
}

/// A sheet of the page's own paper, one tone lighter, laid on the page: a thin warm
/// edge and the garden's flat offset shadow. Content sits on paper, as the garden does.
private struct PaperSheet: ViewModifier {
    let radius: CGFloat
    @Environment(\.paper) private var paper
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content.background {
            ZStack {
                // Flat like the garden's cut pieces: light from the top left, no blur.
                shape.fill(Color.black.opacity(dark ? 0.32 : 0.07)).offset(x: 1, y: 2)
                shape.fill(paper)
                shape.fill(Color.white.opacity(dark ? 0.05 : 0.55))
                shape.strokeBorder(Zen.Palette(scheme).ink.opacity(dark ? 0.9 : 0.35), lineWidth: 0.5)
            }
        }
    }
}

extension View {
    /// Lays the view on a sheet of the page's paper.
    func paperSheet(radius: CGFloat = 10) -> some View { modifier(PaperSheet(radius: radius)) }

    func cardBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).paperSheet()
    }
}

/// Where a garden band meets the page: the band is a sheet torn across the bottom
/// and laid on the page. The tear shows the paper's pale core and drops a thin
/// flat shadow on the page. It replaces a divider, so it is part of the page, not decoration.
struct TornEdge: View {
    var height: CGFloat = 12
    @Environment(\.paper) private var paper
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let dark = scheme == .dark
            let tear = Self.tear(width: size.width, line: size.height * 0.45)
            var below = tear
            below.addLine(to: CGPoint(x: size.width + 4, y: size.height))
            below.addLine(to: CGPoint(x: -4, y: size.height))
            below.closeSubpath()
            context.fill(below, with: .color(paper))
            // The band's shadow on the page, just under the tear.
            var shadow = context
            shadow.clip(to: below)
            shadow.stroke(tear, with: .color(.black.opacity(dark ? 0.45 : 0.12)), lineWidth: 4)
            // The torn fibres: a pale line on the band's side of the tear.
            var lip = context
            lip.translateBy(x: 0, y: -0.8)
            lip.stroke(tear, with: .color(.white.opacity(dark ? 0.16 : 0.75)), lineWidth: 1.4)
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A torn line: small rough steps over a slow wave. Seeded by position, so it
    /// keeps its shape as the window resizes.
    private static func tear(width: CGFloat, line: CGFloat) -> Path {
        var path = Path()
        var x: CGFloat = -4
        path.move(to: CGPoint(x: x, y: line))
        while x <= width + 4 {
            var numbers = SeededNumbers(seed: UInt64(max(0, x + 4)))
            // Mostly fine fibres, now and then a deeper bite, over two slow waves.
            let rough = (numbers.next() - 0.5) * 2.2, bite = numbers.next() > 0.9 ? numbers.next() * 2.2 : 0
            let wave = sin(x / 140) * 1.6 + sin(x / 37 + 1.3) * 0.8
            path.addLine(to: CGPoint(x: x, y: line + rough + bite + wave))
            x += 2 + numbers.next() * 3
        }
        return path
    }
}
