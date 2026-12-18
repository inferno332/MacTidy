// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// What Roly is doing. Each pose stands for real app state; see docs/identity.md.
public enum RolyPose: String, CaseIterable, Sendable {
    case idle, working, discovering, cleaning, celebrating, worried, resting
    /// Rolled up and rolling in place: the loader for short waits.
    case rolling

    /// Whether the pose shows ongoing work, and so may keep moving.
    public var loops: Bool { self == .working || self == .cleaning || self == .rolling }
}

/// Roly the pill bug, drawn as a puppet: body, head, brows, antennae, legs and props are separate
/// parts driven by a `Rig`. The drawing is 150 × 110 units, standing on the ground at y = 100, facing right.
enum Roly {
    static let canvas = CGSize(width: 150, height: 110)

    enum Mouth { case smile, open, grin, wobble }

    struct Rig {
        var lift: CGFloat = 0
        /// Degrees; positive dips the head.
        var tilt: CGFloat = 0
        var pivot = pt(30, 99)
        var squash: CGFloat = 1
        /// Antenna angles in degrees from straight up, positive towards the front: base, then elbow.
        var near: (CGFloat, CGFloat) = (22, 38)
        var far: (CGFloat, CGFloat) = (6, 34)
        var brow: CGFloat = 0
        var worry: CGFloat = 0
        var eye: CGFloat = 1
        var look = CGPoint(x: 0.7, y: 0)
        var blink = false
        var mouth = Mouth.smile
        var step: CGFloat?
        var flutter: CGFloat = 0
        var ball: CGFloat?
        var magnifier = false
        var marks: Marks = .none
    }

    enum Marks { case none, surprise, sparkle, sweat }

    // MARK: Poses

    /// The rig for `pose` at time `t`. With no time it is the pose's still frame.
    static func rig(_ pose: RolyPose, t: Double?) -> Rig {
        var rig = Rig()
        let time = t ?? 0, moving = t != nil
        switch pose {
        case .idle, .resting, .rolling:
            break
        case .working:
            rig.magnifier = true
            rig.near = (58, -6)
            rig.far = (2, 30)
            rig.brow = 0.4
            rig.mouth = .smile
            rig.look = CGPoint(x: 1, y: -0.2)
            if moving {
                // Shuffling along with the glass held out, sweeping it up and down.
                rig.step = time * 9
                rig.lift = abs(sin(time * 9)) * 1.2
                rig.near.0 += sin(time * 2.2) * 9
                rig.near.1 += sin(time * 2.2 + 0.6) * 6
                rig.look.y = -0.2 + sin(time * 2.2) * 0.5
            }
        case .discovering:
            rig.near = (14, 2)
            rig.far = (-6, -2)
            rig.brow = 1
            rig.eye = 1.18
            rig.look = CGPoint(x: 0.3, y: -0.5)
            rig.mouth = .open
            rig.marks = .surprise
            rig.tilt = -4
        case .cleaning:
            rig.tilt = 7
            rig.pivot = pt(22, 99)
            rig.near = (78, 14)
            rig.far = (70, 18)
            rig.brow = -0.3
            rig.mouth = .grin
            rig.ball = 0
            rig.flutter = -8
            if moving {
                rig.step = time * 11
                rig.ball = CGFloat(time * 3.4)
                rig.lift = abs(sin(time * 11)) * 0.8
                rig.flutter = -8 + sin(time * 14) * 6
            }
        case .celebrating:
            rig.tilt = -17
            rig.lift = 3
            rig.near = (34, 26)
            rig.far = (-26, -24)
            rig.brow = 0.9
            rig.mouth = .grin
            rig.look = CGPoint(x: 0.3, y: -0.6)
            rig.marks = .sparkle
            rig.flutter = 10
        case .worried:
            rig.near = (70, 60)
            rig.far = (58, 56)
            rig.worry = 1
            rig.brow = 0.2
            rig.mouth = .wobble
            rig.look = CGPoint(x: -0.6, y: 0.4)
            rig.squash = 0.96
            rig.marks = .sweat
        }
        // A blink now and then, only while it is moving anyway.
        if moving, pose != .discovering, time.truncatingRemainder(dividingBy: 3.7) < 0.12 { rig.blink = true }
        return rig
    }

    static func draw(_ pose: RolyPose, t: Double?, hop: CGFloat = 0, in pen: Pen) {
        if pose == .resting || pose == .rolling {
            ball(pen, rolling: pose == .rolling ? CGFloat((t ?? 0) * 4) : nil, hop: hop)
            return
        }
        var rig = rig(pose, t: t)
        rig.lift += hop
        rig.squash *= 1 + hop * 0.012
        standing(pen, rig)
    }

    // MARK: Standing Roly

    static let body = Path.curve(pt(22, 93), [
        (pt(12, 84), pt(19, 55), pt(40, 45)),
        (pt(55, 36), pt(70, 33), pt(82, 37)),
        (pt(94, 41), pt(102, 55), pt(101, 71)),
        (pt(100, 83), pt(99, 90), pt(93, 93)),
        (pt(70, 97), pt(42, 97), pt(22, 93)),
    ])

    static let head = Path.curve(pt(84, 64), [
        (pt(88, 57), pt(100, 55), pt(106, 61)),
        (pt(112, 67), pt(113, 79), pt(109, 87)),
        (pt(105, 95), pt(93, 97), pt(87, 92)),
        (pt(81, 86), pt(80, 72), pt(84, 64)),
    ])

    static let band = Path.curve(pt(73, 37), [
        (pt(76, 34), pt(81, 34), pt(85, 38)),
        (pt(89, 49), pt(92, 61), pt(90, 72)),
        (pt(87, 75), pt(83, 76), pt(80, 75)),
        (pt(79, 61), pt(77, 47), pt(73, 37)),
    ])

    private static func standing(_ pen: Pen, _ rig: Rig) {
        ground(pen, width: 86 - rig.lift * 2.5, center: 60)
        let pivot = rig.pivot
        let transform = CGAffineTransform(translationX: pivot.x, y: pivot.y - rig.lift)
            .rotated(by: rig.tilt * .pi / 180)
            .scaledBy(x: 1 / rig.squash.squareRoot(), y: rig.squash)
            .translatedBy(x: -pivot.x, y: -pivot.y)
        let p = pen.moved(transform)

        // Legs first, so the body sits over them.
        for (index, x) in [36.0, 50, 66, 80].enumerated() {
            let swing = rig.step.map { sin($0 + CGFloat(index) * .pi / 2) } ?? 0
            let foot = rig.step.map { max(0, -cos($0 + CGFloat(index) * .pi / 2)) * 2.2 } ?? 0
            let leg = Path.curve(pt(x - 3.5, 84), [
                (pt(x - 3.5, 90), pt(x - 3 + swing * 2, 99 - foot), pt(x + swing * 3, 99.5 - foot)),
                (pt(x + 3 + swing * 3, 99.5 - foot), pt(x + 4, 95 - foot), pt(x + 3.5, 84)),
            ])
            p.shape(leg, Ink.cobaltDeep)
        }
        // Tail prongs.
        p.line(.curve(pt(23, 87), [(pt(19, 86), pt(16, 85), pt(11, 86))], close: false))
        p.line(.curve(pt(24, 91), [(pt(20, 92), pt(16, 94), pt(12, 96))], close: false))

        p.shape(body, Ink.cobalt)
        p.shade(.curve(pt(0, 83), [(pt(30, 76), pt(66, 90), pt(120, 77))]).union(Path(CGRect(x: 0, y: 82, width: 120, height: 40))), inside: body, Ink.cobaltDeep)
        p.inside(body) { inner in
            // Four lines make the five plates; the fifth edge is the bandana.
            for (bottom, top) in [(29.0, 35.0), (42, 47), (55, 59), (66, 69)] {
                inner.detail(.curve(pt(bottom, 102), [(pt(bottom + 10, 70), pt(top + 8, 50), pt(top, 26))], close: false))
            }
        }

        // The bandana, then its knot and tails, which flutter.
        p.shape(band, Ink.marigold)
        p.shade(Path(CGRect(x: 60, y: 60, width: 40, height: 20)), inside: band, Ink.marigoldDeep)
        let knot = pt(77, 35)
        let tails = p.moved(CGAffineTransform(translationX: knot.x, y: knot.y).rotated(by: rig.flutter * .pi / 180).translatedBy(x: -knot.x, y: -knot.y))
        tails.shape(.curve(pt(76, 35), [(pt(71, 33), pt(63, 32), pt(56, 35)), (pt(63, 38), pt(70, 38), pt(76, 37))]), Ink.marigold)
        tails.shape(.curve(pt(77, 33), [(pt(73, 28), pt(67, 24), pt(60, 24)), (pt(65, 29), pt(71, 33), pt(78, 35))]), Ink.marigold)
        p.shape(.oval(knot, 7.5, 6.5), Ink.marigold)

        let nearBase = pt(100, 60), farBase = pt(91, 58)
        antenna(p, from: farBase, angles: rig.far, magnifier: false)
        p.shape(head, Ink.cobaltLight)
        p.shade(.curve(pt(100, 100), [(pt(110, 88), pt(112, 76), pt(108, 64))]).union(Path(CGRect(x: 108, y: 55, width: 10, height: 50))), inside: head, Color(hex: 0x8E99EC))
        face(p, rig)
        antenna(p, from: nearBase, angles: rig.near, magnifier: rig.magnifier)

        if let roll = rig.ball { dustBall(p, center: pt(129, 85), radius: 15, roll: roll) }
        marks(p, rig.marks)
    }

    private static func ground(_ pen: Pen, width: CGFloat, center: CGFloat) {
        // A flat hard shadow on the ground, only in the shadow pass.
        guard pen.isShadow, pen.spread == 0 else { return }
        pen.context.fill(.oval(pt(center - Ink.shadowOffset.width, 100.5 - Ink.shadowOffset.height), max(width, 30), 7), with: .color(.black))
    }

    private static func face(_ p: Pen, _ rig: Rig) {
        let eyes: [(CGPoint, CGFloat, CGFloat)] = [(pt(92, 73), 7, 11), (pt(101.5, 74), 8.5, 12.5)]
        for (center, width, height) in eyes {
            if rig.blink {
                p.detail(.curve(pt(center.x - width / 2, center.y + 1), [(pt(center.x - 1, center.y + 3.5), pt(center.x + 1, center.y + 3.5), pt(center.x + width / 2, center.y + 1))], close: false), width: Ink.line * 0.8)
            } else {
                p.shape(.oval(center, width, height * rig.eye), Ink.card)
                let pupil = pt(center.x + rig.look.x * width * 0.2, center.y + rig.look.y * height * rig.eye * 0.2)
                p.fill(.oval(pupil, width * 0.5, width * 0.56), Ink.ink)
                p.fill(.oval(pt(pupil.x + 0.9, pupil.y - 1), 1.3, 1.3), Ink.card)
            }
        }
        // Brows carry most of the feeling: raised, flat, or tilted in with worry.
        let raise = rig.brow * 2.6 + (rig.eye - 1) * 6, tilt = rig.worry * 3
        p.detail(.line([pt(88.5, 64.5 - raise + tilt * 0.4), pt(95, 64 - raise - tilt)]), width: Ink.line * 0.85)
        p.detail(.line([pt(97.5, 64 - raise - tilt), pt(105.5, 64.5 - raise + tilt * 0.5)]), width: Ink.line * 0.85)

        switch rig.mouth {
        case .smile:
            p.detail(.curve(pt(95, 86), [(pt(96.5, 88.5), pt(99.5, 88.5), pt(101, 86))], close: false))
        case .open:
            p.shape(.oval(pt(97.5, 87.5), 4, 5), Ink.ink)
        case .grin:
            let grin = Path.curve(pt(93, 84.5), [(pt(95, 85.5), pt(101, 85.5), pt(104, 84)), (pt(103, 91), pt(95, 92), pt(93, 84.5))])
            p.shape(grin, Ink.ink)
            p.fill(.curve(pt(96, 89.6), [(pt(97.5, 88), pt(100, 88), pt(101.5, 89.4)), (pt(99.5, 90.8), pt(97.5, 90.8), pt(96, 89.6))]), Ink.tomato)
        case .wobble:
            p.detail(.line([pt(94, 88), pt(96, 86.5), pt(98, 88), pt(100, 86.5), pt(102, 88)]))
        }
    }

    /// An antenna bends once, at the elbow, and ends in a round knob. It is also Roly's hand.
    private static func antenna(_ p: Pen, from base: CGPoint, angles: (CGFloat, CGFloat), magnifier: Bool) {
        func step(_ from: CGPoint, _ degrees: CGFloat, _ length: CGFloat) -> CGPoint {
            let radians = degrees * .pi / 180
            return pt(from.x + sin(radians) * length, from.y - cos(radians) * length)
        }
        let elbow = step(base, angles.0, 18), tip = step(elbow, angles.0 + angles.1, 15)
        p.line(.curve(base, [(step(base, angles.0, 8), step(elbow, angles.0 + 180, 5), elbow), (step(elbow, angles.0 + angles.1, 5), step(tip, angles.0 + angles.1 + 180, 5), tip)], close: false))
        if magnifier {
            let direction = angles.0 + angles.1
            let lens = step(tip, direction, 13)
            p.line(.line([tip, step(tip, direction, 5.5)]), width: 5.5)
            p.shape(.oval(lens, 18, 18), Ink.card)
            p.fill(.oval(lens, 11, 11), Ink.cobaltLight.opacity(0.5))
            p.detail(.curve(pt(lens.x - 5, lens.y - 1), [(pt(lens.x - 4.6, lens.y - 4), pt(lens.x - 2.5, lens.y - 5.4), pt(lens.x + 0.5, lens.y - 5.6))], close: false), width: Ink.detail * 0.9)
        } else {
            p.shape(.oval(tip, 6.2, 6.2), Ink.ink)
        }
    }

    private static func marks(_ p: Pen, _ marks: Marks) {
        switch marks {
        case .none: break
        case .surprise:
            // Three short strokes of surprise above the head.
            for (from, to) in [(pt(118, 50), pt(126, 44)), (pt(121, 59), pt(131, 58)), (pt(112, 43), pt(115, 34))] {
                p.line(.line([from, to]))
            }
        case .sparkle:
            for (center, size) in [(pt(122, 30), 9.0), (pt(134, 50), 6.0), (pt(58, 16), 6.5)] {
                p.shape(sparkle(center, size), Ink.marigold)
            }
        case .sweat:
            p.shape(.curve(pt(116, 56), [(pt(119, 61), pt(121, 64), pt(120, 67)), (pt(119, 70), pt(113, 70), pt(112.5, 67)), (pt(112, 64), pt(114, 60), pt(116, 56))]), Ink.cobaltLight)
        }
    }

    static func sparkle(_ c: CGPoint, _ r: CGFloat) -> Path {
        let k = r * 0.22
        return .curve(pt(c.x, c.y - r), [
            (pt(c.x + k, c.y - k), pt(c.x + k, c.y - k), pt(c.x + r, c.y)),
            (pt(c.x + k, c.y + k), pt(c.x + k, c.y + k), pt(c.x, c.y + r)),
            (pt(c.x - k, c.y + k), pt(c.x - k, c.y + k), pt(c.x - r, c.y)),
            (pt(c.x - k, c.y - k), pt(c.x - k, c.y - k), pt(c.x, c.y - r)),
        ])
    }

    // MARK: Rolled up

    /// Roly rolled into a ball: asleep when still, the loader when rolling.
    private static func ball(_ pen: Pen, rolling: CGFloat?, hop: CGFloat) {
        let center = pt(64, 76 - hop - (rolling.map { abs(sin($0)) * 1.5 } ?? 0))
        ground(pen, width: 52 - hop * 2, center: 64)
        let shell = Path.curve(pt(center.x - 25, center.y + 4), [
            (pt(center.x - 26, center.y - 14), pt(center.x - 12, center.y - 24), pt(center.x + 3, center.y - 23)),
            (pt(center.x + 18, center.y - 22), pt(center.x + 27, center.y - 10), pt(center.x + 25, center.y + 6)),
            (pt(center.x + 23, center.y + 19), pt(center.x + 10, center.y + 25), pt(center.x - 3, center.y + 24)),
            (pt(center.x - 16, center.y + 23), pt(center.x - 24, center.y + 15), pt(center.x - 25, center.y + 4)),
        ])
        let spin = rolling ?? 0
        pen.shape(shell, Ink.cobalt)
        pen.shade(.oval(pt(center.x + 14, center.y + 18), 50, 26), inside: shell, Ink.cobaltDeep)
        pen.inside(shell) { inner in
            let turned = inner.moved(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: spin).translatedBy(x: -center.x, y: -center.y))
            for offset in [-15.0, -5, 5, 15] {
                turned.detail(.curve(pt(center.x + offset - 12, center.y + 30), [(pt(center.x + offset + 8, center.y + 8), pt(center.x + offset + 8, center.y - 8), pt(center.x + offset - 6, center.y - 30))], close: false))
            }
        }
        if rolling == nil {
            // Asleep: the bandana knot on top, a closed eye peeking from the gap, antennae tips tucked.
            pen.shape(.curve(pt(center.x + 4, center.y - 24), [(pt(center.x + 1, center.y - 31), pt(center.x - 6, center.y - 35), pt(center.x - 12, center.y - 34)), (pt(center.x - 7, center.y - 28), pt(center.x - 2, center.y - 24), pt(center.x + 4, center.y - 21))]), Ink.marigold)
            pen.shape(.oval(pt(center.x + 6, center.y - 23), 8, 6.5), Ink.marigold)
            let face = Path.curve(pt(center.x + 10, center.y + 2), [(pt(center.x + 12, center.y - 6), pt(center.x + 22, center.y - 8), pt(center.x + 26, center.y)), (pt(center.x + 29, center.y + 8), pt(center.x + 24, center.y + 17), pt(center.x + 17, center.y + 16)), (pt(center.x + 11, center.y + 15), pt(center.x + 9, center.y + 9), pt(center.x + 10, center.y + 2))])
            pen.shape(face, Ink.cobaltLight)
            pen.detail(.curve(pt(center.x + 14, center.y + 4), [(pt(center.x + 15.5, center.y + 7), pt(center.x + 19, center.y + 7), pt(center.x + 20.5, center.y + 4))], close: false), width: Ink.line * 0.8)
            pen.detail(.curve(pt(center.x + 18, center.y + 11), [(pt(center.x + 19, center.y + 12), pt(center.x + 21, center.y + 12), pt(center.x + 22, center.y + 11))], close: false), width: Ink.detail * 0.9)
            for (corner, size) in [(pt(center.x + 26, center.y - 34), 8.0), (pt(center.x + 39, center.y - 46), 6.0)] {
                pen.line(.line([corner, pt(corner.x + size, corner.y), pt(corner.x, corner.y + size), pt(corner.x + size, corner.y + size)]), width: Ink.line * 0.85)
            }
        } else {
            // Rolling: the knot comes round with the shell.
            let knot = pt(center.x + cos(spin - .pi / 2) * 23, center.y + sin(spin - .pi / 2) * 23)
            pen.shape(.oval(knot, 8, 7), Ink.marigold)
        }
    }

    // MARK: The dust ball

    /// What a scan gathers: a lumpy ball of lint with scraps sticking out. `roll` turns it.
    static func dustBall(_ p: Pen, center c: CGPoint, radius r: CGFloat, roll: CGFloat) {
        let turned = p.moved(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: roll).translatedBy(x: -c.x, y: -c.y))
        // Hand-placed lumps, so it never reads as a circle.
        let lumps: [CGFloat] = [1.0, 0.9, 1.06, 0.94, 1.02, 0.88, 1.05, 0.95, 1.0]
        var outline: [CGPoint] = []
        for (index, scale) in lumps.enumerated() {
            let angle = CGFloat(index) / CGFloat(lumps.count) * 2 * .pi
            outline.append(pt(c.x + cos(angle) * r * scale, c.y + sin(angle) * r * scale))
        }
        var shape = Path()
        shape.move(to: midpoint(outline[outline.count - 1], outline[0]))
        for index in outline.indices {
            let next = outline[(index + 1) % outline.count]
            shape.addQuadCurve(to: midpoint(outline[index], next), control: pt(outline[index].x + (outline[index].x - c.x) * 0.14, outline[index].y + (outline[index].y - c.y) * 0.14))
        }
        shape.closeSubpath()
        // A torn scrap of a document and a cobalt chip stick out of the lint.
        let scrap = Path.curve(pt(c.x - r * 0.2, c.y - r * 0.6), [(pt(c.x - r * 0.1, c.y - r * 1.1), pt(c.x - r * 0.1, c.y - r * 1.1), pt(c.x + r * 0.45, c.y - r * 1.3)), (pt(c.x + r * 0.55, c.y - r * 0.9), pt(c.x + r * 0.55, c.y - r * 0.9), pt(c.x + r * 0.5, c.y - r * 0.5))])
        turned.shape(scrap, Ink.card)
        turned.detail(.line([pt(c.x + r * 0.05, c.y - r * 0.95), pt(c.x + r * 0.38, c.y - r * 1.05)]), width: Ink.detail * 0.8)
        turned.shape(.curve(pt(c.x + r * 0.7, c.y + r * 0.2), [(pt(c.x + r * 1.2, c.y + r * 0.1), pt(c.x + r * 1.2, c.y + r * 0.1), pt(c.x + r * 1.25, c.y + r * 0.45)), (pt(c.x + r * 1.0, c.y + r * 0.7), pt(c.x + r * 1.0, c.y + r * 0.7), pt(c.x + r * 0.7, c.y + r * 0.2))]), Ink.cobalt)
        turned.shape(shape, Ink.lint)
        turned.shade(.oval(pt(c.x + r * 0.5, c.y + r * 0.7), r * 2, r * 1.1), inside: shape, Ink.lintDeep)
        turned.inside(shape) { inner in
            inner.detail(.curve(pt(c.x - r * 0.75, c.y - r * 0.1), [(pt(c.x - r * 0.45, c.y - r * 0.25), pt(c.x - r * 0.2, c.y - r * 0.05), pt(c.x + r * 0.15, c.y - r * 0.3))], close: false))
            inner.detail(.curve(pt(c.x - r * 0.45, c.y + r * 0.45), [(pt(c.x - r * 0.2, c.y + r * 0.3), pt(c.x + r * 0.05, c.y + r * 0.5), pt(c.x + r * 0.35, c.y + r * 0.3))], close: false))
            inner.detail(.line([pt(c.x + r * 0.35, c.y - r * 0.55), pt(c.x + r * 0.6, c.y - r * 0.4)]))
        }
    }

    private static func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint { pt((a.x + b.x) / 2, (a.y + b.y) / 2) }
}
