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
/// they are while `isPaused`, so a pile can be chosen in peace, and are not
/// drawn at all with Reduce Motion.
struct FallingLeaves: View {
    var isPaused = false
    var count = 5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    /// Time is counted only while the leaves move, so a pause holds them in place.
    @State private var clock = PausableClock()

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 24, paused: isPaused)) { timeline in
                let time = clock.time(at: timeline.date, isPaused: isPaused)
                Canvas { context, size in
                    let palette = Zen.Palette(scheme)
                    var numbers = SeededNumbers(seed: 99)
                    for _ in 0..<count {
                        let start = numbers.next(), period = 14 + numbers.next() * 10, offset = numbers.next() * period
                        let sway = 14 + numbers.next() * 22, spin = (numbers.next() - 0.5) * 2, tone = numbers.next()
                        let phase = ((time + offset) / period).truncatingRemainder(dividingBy: 1)
                        let x = (start * 1.1 - 0.05) * size.width + phase * size.width * 0.18 + sin(time / 1.7 + offset) * sway
                        let y = -20 + phase * (size.height + 40)
                        var leaf = context
                        leaf.translateBy(x: x, y: y)
                        leaf.rotate(by: .radians(time * spin * 0.8 + sin(time / 1.3 + offset) * 0.6))
                        let color = tone < 0.5 ? palette.leaf : tone < 0.8 ? palette.leafDark : palette.leafPale
                        // Nearer the eye than the garden, so larger. A flat offset shadow
                        // instead of a blurred one keeps each frame cheap.
                        let shape = ZenGarden.mapleLeaf(size: 24 + tone * 8)
                        var shadow = leaf
                        shadow.translateBy(x: 5, y: 9)
                        shadow.fill(shape, with: .color(palette.shadow.opacity(0.6)))
                        leaf.fill(shape, with: .color(color))
                        leaf.stroke(shape, with: .color(palette.ink), lineWidth: 0.8)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Seconds that pass only while not paused.
@MainActor private final class PausableClock {
    private var total: TimeInterval = 0
    private var last: Date?

    func time(at date: Date, isPaused: Bool) -> TimeInterval {
        if let last, !isPaused { total += min(date.timeIntervalSince(last), 0.1) }
        last = date
        return total
    }
}
