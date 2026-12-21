// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Roly in a pose. A new pose plays one short hop, then holds still; only poses that stand
/// for ongoing work keep moving. With Reduce Motion every pose is its still frame.
public struct RolyView: View {
    let pose: RolyPose
    var animates: Bool

    public init(_ pose: RolyPose, animates: Bool = true) {
        self.pose = pose
        self.animates = animates
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        let moves = animates && !reduceMotion
        Group {
            let frames = PixelArt.rolyFrames(pose, dark: scheme == .dark)
            if let sprite = frames.first {
                if moves && pose == .rolling {
                    let rollFrames = (1...4).compactMap { PixelArt.namedImage("roly-roll-\($0)", dark: scheme == .dark) }
                    if rollFrames.count == 4 {
                        TimelineView(.periodic(from: .now, by: 1.0 / 6.0)) { context in
                            let step = Int(context.date.timeIntervalSinceReferenceDate * 6.0) % 4
                            PixelSprite(image: rollFrames[step])
                        }
                    } else {
                        TimelineView(.periodic(from: .now, by: 1.0 / 4.0)) { context in
                            let step = Int(context.date.timeIntervalSinceReferenceDate * 4.0) % 4
                            PixelSprite(image: sprite, rotationQuarterTurns: step)
                        }
                    }
                } else if moves && frames.count >= 2 {
                    let interval = pose == .worried ? 0.45 : (pose == .working ? 0.38 : 0.85)
                    TimelineView(.periodic(from: .now, by: interval)) { context in
                        let idx = Int(context.date.timeIntervalSinceReferenceDate / interval) % frames.count
                        PixelSprite(image: frames[idx])
                    }
                } else if moves && pose == .cleaning {
                    TimelineView(.periodic(from: .now, by: 1.0 / 6.0)) { context in
                        let bob: CGFloat = Int(context.date.timeIntervalSinceReferenceDate * 6.0).isMultiple(of: 2) ? 0 : 1
                        PixelSprite(image: sprite)
                            .offset(x: bob, y: 0)
                    }
                } else if moves {
                    PixelSprite(image: sprite)
                        .keyframeAnimator(initialValue: CGFloat(0), trigger: pose) { content, hop in
                            content.offset(y: -hop)
                        } keyframes: { _ in
                            KeyframeTrack {
                                CubicKeyframe(7 * 0.6, duration: 0.14)
                                CubicKeyframe(-1.5 * 0.6, duration: 0.14)
                                SpringKeyframe(0, duration: 0.2, spring: .snappy)
                            }
                        }
                } else {
                    PixelSprite(image: sprite)
                }
            } else if moves && pose.loops {
                TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                    RolyCanvas(pose: pose, t: context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600), hop: 0)
                }
            } else if moves {
                RolyCanvas(pose: pose, t: nil, hop: 0)
                    .keyframeAnimator(initialValue: CGFloat(0), trigger: pose) { _, hop in
                        RolyCanvas(pose: pose, t: nil, hop: hop)
                    } keyframes: { _ in
                        // A quick hop and a soft landing: a reaction, then stillness.
                        KeyframeTrack {
                            CubicKeyframe(7, duration: 0.14)
                            CubicKeyframe(-1.5, duration: 0.14)
                            SpringKeyframe(0, duration: 0.2, spring: .snappy)
                        }
                    }
            } else {
                RolyCanvas(pose: pose, t: nil, hop: 0)
            }
        }
        .aspectRatio(Roly.canvas.width / Roly.canvas.height, contentMode: .fit)
        .accessibilityHidden(true)
    }

}

/// One frame of Roly. The hop is passed in, so the ground shadow shrinks as the body rises.
struct RolyCanvas: View {
    let pose: RolyPose
    let t: Double?
    let hop: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            Pen.render(in: context, size: size, canvas: Roly.canvas, shadow: ArtShadow.opacity(scheme), cut: scheme == .dark ? Ink.cut : nil) { pen in
                Roly.draw(pose, t: t, hop: hop, in: pen.moved(CGAffineTransform(translationX: Roly.inset.width, y: Roly.inset.height)))
            }
        }
    }
}

/// A module's object, drawn as a spot illustration.
public struct ArtObjectView: View {
    let object: ArtObject

    public init(_ object: ArtObject) { self.object = object }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        Group {
            if let spot = PixelArt.spot(object) {
                PixelSprite(image: spot, shadow: scheme == .dark ? nil : PixelArt.spotShadow(object))
            } else {
                Canvas { context, size in
                    Pen.render(in: context, size: size, canvas: Objects.canvas, shadow: ArtShadow.opacity(scheme), cut: scheme == .dark ? Ink.cut : nil) { pen in
                        Objects.draw(object, t: 0.3, in: pen)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

enum ArtShadow {
    static func opacity(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.55 : 0.16 }
}
