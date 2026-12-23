// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Every movement Roly makes. Paper is light: it lifts quickly, settles without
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

/// Runs `body` with a Roly animation, as `withAnimation` does, respecting Reduce Motion.
@discardableResult
func withMotion<Result>(_ animation: Animation, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(Motion.resolved(animation), body)
}

extension View {
    /// Animates changes of `value` with a Roly animation, or a short fade with Reduce Motion.
    func motion(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }

    /// Animates changes of `value` that move or resize things. With Reduce Motion they jump to their place.
    func movement(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MovementModifier(animation: animation, value: value))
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

private struct MovementModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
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

    /// Rows of a group that opens. They have no background, so they wait until the rows below
    /// have mostly moved away, and leave before those come back. Otherwise the texts overlap.
    static var unfold: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.18).delay(Motion.reducesMotion ? 0 : 0.16)),
            removal: .opacity.animation(.easeOut(duration: 0.08))
        )
    }

    /// A bar that comes up from the bottom edge of a page, like the Trash bar.
    static var bottomBar: AnyTransition {
        Motion.reducesMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom))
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
