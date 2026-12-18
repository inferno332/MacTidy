// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

extension Animation {
    /// MacTidy's one movement: quick to start, settling softly, like a card set down.
    /// Every hover uses it, so the app moves the same way everywhere.
    static let paper = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)
}

/// Lifts a card a little under the pointer, with a deeper shadow, the way a
/// card of paper comes off the table. Still when Reduce Motion is on.
private struct HoverLift: ViewModifier {
    let height: CGFloat
    let tilt: Double
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let lifted = isHovered && !reduceMotion
        content
            .rotationEffect(.degrees(lifted ? tilt : 0))
            .offset(y: lifted ? -height : 0)
            .shadow(color: .black.opacity(lifted ? 0.28 : 0), radius: lifted ? height * 3 : 0, y: lifted ? height * 2 : 0)
            .animation(.paper, value: lifted)
            .onHover { isHovered = $0 }
    }
}

extension View {
    /// Lifts the view by `height` points under the pointer, turned by `tilt` degrees.
    func hoverLift(_ height: CGFloat = 3, tilt: Double = 0) -> some View {
        modifier(HoverLift(height: height, tilt: tilt))
    }
}

/// A few maple leaves drifting down across the garden, slowly. They stop where
/// they are while `isPaused`, so a pile can be chosen in peace, and hold
/// still with Reduce Motion.
struct FallingLeaves: View {
    var isPaused = false
    var count = 5
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let palette = Zen.Palette(scheme), size = proxy.size
            MotionLayer(movers: (0..<count).map { index in leaf(index, in: size, palette) })
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Core Animation moves the leaves, so they cost the app nothing while they fall.
    private func leaf(_ index: Int, in size: CGSize, _ palette: Zen.Palette) -> Mover {
        var numbers = SeededNumbers(seed: UInt64(99 + index))
        let start = numbers.next(), period = 14 + numbers.next() * 10, phase = numbers.next()
        let sway = 14 + numbers.next() * 22, spin = (numbers.next() - 0.5) * 8, tone = numbers.next()
        let color = tone < 0.5 ? palette.leaf : tone < 0.8 ? palette.leafDark : palette.leafPale
        let side = 24 + tone * 8
        let width = (size.width / 20).rounded() * 20, height = (size.height / 20).rounded() * 20
        return Mover(id: "leaf \(index)", art: "leaf \(index) \(palette.page)", size: CGSize(width: side + 12, height: side + 16),
                     path: .fall(x: (start * 1.1 - 0.05) * width, top: -20, bottom: height + 20, sway: sway, spin: spin),
                     period: period, phase: phase, rate: isPaused ? 0 : 1) { context in
            // Nearer the eye than the garden, so larger, with a flat offset shadow.
            let shape = ZenGarden.mapleLeaf(size: side)
            var shadow = context
            shadow.translateBy(x: 5, y: 7)
            shadow.fill(shape, with: .color(palette.shadow.opacity(0.6)))
            context.fill(shape, with: .color(color))
            context.stroke(shape, with: .color(palette.ink), lineWidth: 0.8)
        }
    }
}
