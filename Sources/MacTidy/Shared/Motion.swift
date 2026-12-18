// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Every movement MacTidy makes. Paper is light: it lifts quickly, settles without
/// bouncing, and only a flip may overshoot a little. Views take their timing from
/// here, so the app moves the same way everywhere.
///
/// With Reduce Motion, `Motion.resolved` turns each of them into a short fade.
/// Views that move things (offsets, scale, rotation) also check Reduce Motion and
/// keep them still, so only opacity and colour change.
enum Motion {
    /// The answer to a click: quick, no bounce, felt in the same frame.
    static let press = Animation.snappy(duration: 0.15)
    /// A card coming off the table under the pointer.
    static let lift = Animation.spring(duration: 0.3, bounce: 0.1)
    /// Layout that changes: groups opening, rows leaving, results arriving.
    static let settle = Animation.spring(duration: 0.4, bounce: 0)
    /// A new page laid on the table.
    static let page = Animation.spring(duration: 0.35, bounce: 0)
    /// A tile turning over from false to true.
    static let flip = Animation.spring(duration: 0.45, bounce: 0.15)
    /// Leaves stirred by the pointer: they overshoot and settle. The one bouncy movement, kept to leaves.
    static let rustle = Animation.spring(duration: 0.35, bounce: 0.4)
    /// How far a new page rises as it arrives.
    static let rise: CGFloat = 6

    /// What Reduce Motion leaves of any movement: a short fade.
    static let still = Animation.easeInOut(duration: 0.15)

    static var reducesMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// `animation`, or a short fade when Reduce Motion is on.
    static func resolved(_ animation: Animation) -> Animation { reducesMotion ? still : animation }
}

/// Runs `body` with a MacTidy animation, as `withAnimation` does, respecting Reduce Motion.
@discardableResult
func withMotion<Result>(_ animation: Animation, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(Motion.resolved(animation), body)
}

extension View {
    /// Animates changes of `value` with a MacTidy animation, or a short fade with Reduce Motion.
    func motion(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? Motion.still : animation, value: value)
    }
}

extension AnyTransition {
    /// A page laid down: it fades in and rises a few points; the old one fades out at once.
    /// Only fades with Reduce Motion.
    static var pageArrival: AnyTransition {
        let arrive: AnyTransition = Motion.reducesMotion ? .opacity : .opacity.combined(with: .offset(y: Motion.rise))
        return .asymmetric(insertion: arrive, removal: .opacity.animation(.easeOut(duration: 0.1)))
    }

    /// Something new on a page, like a result: it rises from just below.
    static var rise: AnyTransition {
        Motion.reducesMotion ? .opacity : .opacity.combined(with: .offset(y: Motion.rise))
    }
}

/// Lifts a card a little under the pointer, the way a card of paper comes off the
/// table: the flat shadow falls further. Still when Reduce Motion is on.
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
            .shadow(color: .black.opacity(lifted ? 0.18 : 0), radius: lifted ? 1 : 0, x: lifted ? height * 0.6 : 0, y: lifted ? height * 1.4 : 0)
            .animation(Motion.lift, value: lifted)
            .onHover { isHovered = $0 }
    }
}

extension View {
    /// Lifts the view by `height` points under the pointer, turned by `tilt` degrees.
    func hoverLift(_ height: CGFloat = 3, tilt: Double = 0) -> some View {
        modifier(HoverLift(height: height, tilt: tilt))
    }
}

/// A plain button that gives way under the click, like card pressed onto the table.
/// With Reduce Motion it only dims.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
            .opacity(pressed ? 0.85 : 1)
            .animation(Motion.press, value: pressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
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
