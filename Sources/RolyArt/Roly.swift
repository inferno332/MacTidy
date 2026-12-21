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

/// Roly the pill bug, drawn as a puppet: shell, head, lids, brows, antennae, legs and props are separate
/// parts driven by a `Rig`. The drawing stands on the ground at y = 100 and faces right; `canvas` leaves room above.
///
/// The silhouette: a tall lopsided shell, highest behind the middle, a small head pushed low and forward
/// under it, a coral bulb of a nose, mismatched eyes under heavy lids, and a fringe of tiny legs.
enum Roly {
    static let canvas = CGSize(width: 162, height: 122)
    /// How far the drawing sits down and in from the canvas corner, so raised antennae and props stay inside.
    static let inset = CGSize(width: 2, height: 12)

    enum Mouth { case smile, open, grin, wobble, flat, puff }
    enum Prop { case none, magnifier, fan, mug }
    enum Marks { case none, surprise, sparkle, sweat, steam }

    struct Rig {
        var lift: CGFloat = 0
        /// Degrees; positive dips the head.
        var tilt: CGFloat = 0
        var pivot = pt(30, 99)
        var squash: CGFloat = 1
        /// Antenna angles in degrees from straight up, positive towards the front: base, then elbow.
        var near: (CGFloat, CGFloat) = (34, 46)
        var far: (CGFloat, CGFloat) = (12, 52)
        var brow: CGFloat = 0
        var worry: CGFloat = 0
        var eye: CGFloat = 1
        /// How far the upper lids come down: 0 wide awake, 1 shut.
        var lid: CGFloat = 0.32
        var look = CGPoint(x: 0.6, y: 0.1)
        var blink = false
        var mouth = Mouth.smile
        var step: CGFloat?
        var flutter: CGFloat = 0
        var ball: CGFloat?
        var prop = Prop.none
        /// Degrees the prop turns at the antenna tip, for the fan's flap.
        var propTurn: CGFloat = 0
        var marks: Marks = .none
    }

    // MARK: Poses

    /// The rig for `pose` at time `t`. With no time it is the pose's still frame.
    static func rig(_ pose: RolyPose, t: Double?) -> Rig {
        var rig = Rig()
        let time = t ?? 0, moving = t != nil
        switch pose {
        case .idle, .resting, .rolling:
            break
        case .working:
            rig.prop = .magnifier
            rig.near = (22, 28)
            rig.far = (4, 40)
            rig.brow = 0.5
            rig.lid = 0.15
            rig.mouth = .flat
            rig.look = CGPoint(x: 1, y: -0.1)
            if moving {
                // Shuffling along with the glass held out, sweeping it up and down.
                rig.step = time * 9
                rig.lift = abs(sin(time * 9)) * 1.2
                rig.near.0 += sin(time * 2.2) * 9
                rig.near.1 += sin(time * 2.2 + 0.6) * 6
                rig.look.y = -0.1 + sin(time * 2.2) * 0.5
            }
        case .discovering:
            rig.near = (18, 4)
            rig.far = (-8, -4)
            rig.brow = 1.2
            rig.eye = 1.15
            rig.lid = 0
            rig.look = CGPoint(x: 0.3, y: -0.6)
            rig.mouth = .open
            rig.marks = .surprise
            rig.tilt = -5
        case .cleaning:
            rig.tilt = 8
            rig.pivot = pt(22, 99)
            rig.near = (84, 16)
            rig.far = (74, 22)
            rig.brow = -0.4
            rig.lid = 0.25
            rig.mouth = .grin
            rig.ball = 0
            rig.flutter = -10
            if moving {
                rig.step = time * 11
                rig.ball = CGFloat(time * 3.4)
                rig.lift = abs(sin(time * 11)) * 0.8
                rig.flutter = -10 + sin(time * 14) * 7
            }
        case .celebrating:
            rig.tilt = -16
            rig.lift = 4
            rig.near = (36, 22)
            rig.far = (-30, -26)
            rig.brow = 1
            rig.lid = 0
            rig.mouth = .grin
            rig.look = CGPoint(x: 0.3, y: -0.6)
            rig.marks = .sparkle
            rig.flutter = 14
        case .worried:
            rig.near = (78, 68)
            rig.far = (64, 64)
            rig.worry = 1
            rig.brow = 0.3
            rig.lid = 0.1
            rig.mouth = .wobble
            rig.look = CGPoint(x: -0.6, y: 0.4)
            rig.squash = 0.95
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
        draw(rig, in: pen)
    }

    /// Draws a rig made by hand, for scenes that need a moment no pose covers.
    static func draw(_ rig: Rig, in pen: Pen) { standing(pen, rig) }

    // MARK: Standing Roly

    static let shell = Path.curve(pt(21, 94), [
        (pt(11, 82), pt(11, 52), pt(30, 37)),
        (pt(43, 24), pt(64, 20), pt(79, 29)),
        (pt(92, 37), pt(99, 51), pt(98, 66)),
        (pt(98, 79), pt(96, 89), pt(89, 94)),
        (pt(66, 98.5), pt(40, 98.5), pt(21, 94)),
    ])

    static let head = Path.curve(pt(90, 67), [
        (pt(94, 59), pt(105, 57), pt(112, 62)),
        (pt(119, 67), pt(121, 79), pt(117, 88)),
        (pt(112, 96), pt(99, 97), pt(93, 91)),
        (pt(87, 85), pt(86, 74), pt(90, 67)),
    ])

    /// The knitted scarf round the neck, between shell and head.
    static let scarf = Path.curve(pt(82, 47), [
        (pt(86, 44), pt(91, 45), pt(94, 50)),
        (pt(97, 62), pt(98, 76), pt(95, 91)),
        (pt(92, 94), pt(87, 94), pt(84, 92)),
        (pt(86, 77), pt(86, 61), pt(82, 47)),
    ])

    private static func standing(_ pen: Pen, _ rig: Rig) {
        ground(pen, width: 92 - rig.lift * 2.5, center: 62)
        let pivot = rig.pivot
        let transform = CGAffineTransform(translationX: pivot.x, y: pivot.y - rig.lift)
            .rotated(by: rig.tilt * .pi / 180)
            .scaledBy(x: 1 / rig.squash.squareRoot(), y: rig.squash)
            .translatedBy(x: -pivot.x, y: -pivot.y)
        let p = pen.moved(transform)

        // A fringe of seven tiny legs, first, so the shell sits over them.
        for (index, x) in [28.0, 37, 46, 55, 64, 73, 82].enumerated() {
            var swing = CGFloat((index * 5) % 3) - 1, raise: CGFloat = 0
            if let step = rig.step {
                let phase = step + CGFloat(index) * 0.9
                swing = sin(phase) * 2.4
                raise = max(0, -cos(phase)) * 2.4
            }
            p.line(.line([pt(x, 93), pt(x + swing, 99 - raise)]), width: Ink.line * 0.8)
            p.shape(.oval(pt(x + swing + 1.2, 99.6 - raise), 4.6, 3), Ink.navy)
        }
        // Tail prongs, splayed unevenly.
        p.line(.curve(pt(22, 86), [(pt(17, 84), pt(13, 82), pt(8, 84))], close: false))
        p.line(.curve(pt(23, 91), [(pt(18, 93), pt(14, 96), pt(11, 99))], close: false))

        p.shape(shell, Ink.cobalt)
        p.halftone(.curve(pt(0, 80), [(pt(30, 70), pt(70, 86), pt(120, 64))]).union(Path(CGRect(x: 0, y: 78, width: 120, height: 40))),
                   inside: shell, Ink.cobaltDeep, toward: pt(80, 100), spacing: 3.8, size: 1.9)
        p.inside(shell) { inner in
            // Four seams make the five plates, each a different width, bowing towards the head.
            for (bottom, top) in [(30.0, 33.0), (44, 47), (57, 61), (70, 74)] {
                inner.detail(.curve(pt(bottom, 102), [(pt(bottom + 12, 72), pt(top + 9, 46), pt(top, 18))], close: false))
            }
            // A highlight on the crown of each plate: the one shine on a matt shell.
            for (x, y, length) in [(27.0, 46.0, 7.0), (39, 33, 8), (52, 28, 7), (65, 29, 5)] {
                inner.context.stroke(.curve(pt(x, y), [(pt(x + length * 0.3, y - 2), pt(x + length * 0.7, y - 2.4), pt(x + length, y - 1.6))], close: false),
                                     with: .color(Ink.card.opacity(0.85)), style: Pen.round(Ink.detail * 1.1))
            }
        }

        // The scarf, its stripes, then the knot and tails behind, which flutter.
        let knot = pt(84, 46)
        let tails = p.moved(CGAffineTransform(translationX: knot.x, y: knot.y).rotated(by: rig.flutter * .pi / 180).translatedBy(x: -knot.x, y: -knot.y))
        let tail = Path.curve(pt(83, 45), [(pt(76, 40), pt(66, 38), pt(57, 42)), (pt(59, 46), pt(58, 49), pt(54, 52)), (pt(64, 50), pt(74, 48), pt(84, 49))])
        tails.shape(tail, Ink.mustard)
        tails.inside(tail) { inner in
            for x in [62.0, 70] { inner.context.fill(Path(CGRect(x: x, y: 30, width: 3.4, height: 30)), with: .color(Ink.coral)) }
        }
        p.shape(scarf, Ink.mustard)
        p.inside(scarf) { inner in
            for y in [58.0, 76] { inner.context.fill(Path(CGRect(x: 70, y: y, width: 40, height: 7)), with: .color(Ink.coral)) }
        }
        p.shape(.blob([pt(80, 43), pt(86, 41), pt(89, 46), pt(85, 51), pt(80, 49)]), Ink.mustard)

        // The head is drawn a size up from its plan, at the same line: big face, small body is the joke.
        let h = p.moved(CGAffineTransform(translationX: 92, y: 90).scaledBy(x: 1.25, y: 1.25).translatedBy(x: -92, y: -90), scale: 1.25)
        let nearBase = pt(106, 58), farBase = pt(98, 59)
        antenna(h, from: farBase, angles: rig.far, prop: .none, turn: 0)
        h.shape(head, Ink.cobaltLight)
        h.hatch(.curve(pt(96, 100), [(pt(116, 94), pt(122, 78), pt(117, 60))]).union(Path(CGRect(x: 117, y: 55, width: 10, height: 50))), inside: head)
        face(h, rig)
        antenna(h, from: nearBase, angles: rig.near, prop: rig.prop, turn: rig.propTurn)

        if let roll = rig.ball { dustBall(p, center: pt(137, 89), radius: 11, roll: roll) }
        marks(p, rig.marks)
    }

    private static func ground(_ pen: Pen, width: CGFloat, center: CGFloat) {
        // A flat hard shadow on the ground, only in the shadow pass.
        guard pen.isShadow, pen.spread == 0 else { return }
        pen.context.fill(.oval(pt(center - Ink.shadowOffset.width, 100.5 - Ink.shadowOffset.height), max(width, 30), 7), with: .color(.black))
    }

    private static func face(_ p: Pen, _ rig: Rig) {
        // Mismatched eyes, sitting up on the head: the far one smaller and set back.
        let eyes: [(CGPoint, CGFloat, CGFloat)] = [(pt(100, 65), 8, 11), (pt(110.5, 64), 12, 15)]
        for (center, width, height) in eyes {
            let ball = Path.oval(center, width, height * rig.eye)
            if rig.blink {
                p.shape(ball, Ink.cobaltLight)
                p.detail(.curve(pt(center.x - width / 2, center.y + 1), [(pt(center.x - 1, center.y + 3.5), pt(center.x + 1, center.y + 3.5), pt(center.x + width / 2, center.y + 1))], close: false), width: Ink.line * 0.8)
                continue
            }
            p.shape(ball, Ink.card)
            let pupil = pt(center.x + rig.look.x * width * 0.2, center.y + 1 + rig.look.y * height * rig.eye * 0.18)
            p.fill(.oval(pupil, width * 0.46, width * 0.52), Ink.ink)
            p.fill(.oval(pt(pupil.x + 1, pupil.y - 1.1), 1.4, 1.4), Ink.card)
            if rig.lid > 0.02 {
                // The heavy upper lid: it carries the mood as much as the brows do.
                let edge = center.y - height * rig.eye / 2 + height * rig.eye * rig.lid
                p.inside(ball) { inner in
                    inner.context.fill(Path(CGRect(x: center.x - width, y: center.y - height * 2, width: width * 2, height: edge - (center.y - height * 2))), with: .color(Ink.cobaltLight))
                }
                p.detail(.curve(pt(center.x - width / 2 + 0.5, edge + 0.4), [(pt(center.x - width * 0.2, edge - 0.6), pt(center.x + width * 0.2, edge - 0.6), pt(center.x + width / 2 - 0.5, edge + 0.4))], close: false), width: Ink.line * 0.8)
            }
        }
        // Brows carry most of the feeling: raised, flat, or tilted in with worry. They float, thick.
        let raise = rig.brow * 2.8 + (rig.eye - 1) * 6, tilt = rig.worry * 3.4
        p.line(.line([pt(96, 57.5 - raise + tilt * 0.4), pt(103, 56.5 - raise - tilt)]), width: Ink.line * 1.05)
        p.line(.line([pt(106, 55 - raise - tilt), pt(115.5, 56 - raise + tilt * 0.6)]), width: Ink.line * 1.05)

        // The nose: a coral bulb that pokes past the head. The most remembered thing about Roly.
        p.shape(.blob([pt(115, 74), pt(121, 71), pt(126, 75), pt(125.5, 81), pt(120, 83), pt(115.5, 80)]), Ink.coral)
        p.fill(.oval(pt(120, 74.5), 3, 2), Ink.card.opacity(0.9))

        let m = pt(110, 88)
        switch rig.mouth {
        case .smile:
            p.detail(.curve(pt(m.x - 4, m.y - 1), [(pt(m.x - 2, m.y + 2), pt(m.x + 2.5, m.y + 2), pt(m.x + 5, m.y - 1.5))], close: false), width: Ink.line * 0.8)
        case .flat:
            p.detail(.line([pt(m.x - 3, m.y), pt(m.x + 4, m.y - 0.6)]), width: Ink.line * 0.8)
        case .open:
            p.shape(.oval(pt(m.x + 0.5, m.y + 1), 4.4, 5.6), Ink.ink)
        case .puff:
            p.shape(.oval(pt(m.x + 1, m.y), 3.2, 3.4), Ink.ink)
        case .grin:
            let grin = Path.curve(pt(m.x - 5, m.y - 2), [(pt(m.x - 2, m.y - 1), pt(m.x + 4, m.y - 1), pt(m.x + 7, m.y - 3)), (pt(m.x + 6, m.y + 5), pt(m.x - 3, m.y + 6), pt(m.x - 5, m.y - 2))])
            p.shape(grin, Ink.ink)
            p.fill(.oval(pt(m.x + 1, m.y + 3), 6, 2.6), Ink.coral)
        case .wobble:
            p.detail(.line([pt(m.x - 4, m.y + 1), pt(m.x - 2, m.y - 0.5), pt(m.x, m.y + 1), pt(m.x + 2, m.y - 0.5), pt(m.x + 4, m.y + 1)]), width: Ink.line * 0.75)
        }
    }

    /// An antenna bends once, at the elbow, and ends in a round knob. It is also Roly's hand.
    private static func antenna(_ p: Pen, from base: CGPoint, angles: (CGFloat, CGFloat), prop: Prop, turn: CGFloat) {
        func step(_ from: CGPoint, _ degrees: CGFloat, _ length: CGFloat) -> CGPoint {
            let radians = degrees * .pi / 180
            return pt(from.x + sin(radians) * length, from.y - cos(radians) * length)
        }
        let elbow = step(base, angles.0, 20), tip = step(elbow, angles.0 + angles.1, 17)
        p.line(.curve(base, [(step(base, angles.0, 8), step(elbow, angles.0 + 180, 5), elbow), (step(elbow, angles.0 + angles.1, 6), step(tip, angles.0 + angles.1 + 180, 5), tip)], close: false), width: Ink.line * 0.9)
        let direction = angles.0 + angles.1
        switch prop {
        case .magnifier:
            let lens = step(tip, direction, 13)
            p.line(.line([tip, step(tip, direction, 5.5)]), width: 5.5)
            p.shape(.oval(lens, 18, 18), Ink.card)
            p.fill(.oval(lens, 11, 11), Ink.cobaltLight.opacity(0.5))
            p.detail(.curve(pt(lens.x - 5, lens.y - 1), [(pt(lens.x - 4.6, lens.y - 4), pt(lens.x - 2.5, lens.y - 5.4), pt(lens.x + 0.5, lens.y - 5.6))], close: false), width: Ink.detail * 0.9)
        case .fan:
            // A folded paper fan, flapping: ribs fanned from the tip.
            let f = p.moved(CGAffineTransform(translationX: tip.x, y: tip.y).rotated(by: (direction + turn) * .pi / 180))
            let leaf = Path.curve(pt(0, 0), [(pt(-10, -10), pt(-16, -24), pt(-12, -30)), (pt(-4, -34), pt(6, -34), pt(13, -29)), (pt(15, -22), pt(9, -9), pt(0, 0))])
            f.shape(leaf, Ink.coral)
            f.inside(leaf) { inner in
                for a in stride(from: -0.55, through: 0.6, by: 0.23) {
                    inner.detail(.line([pt(0, 0), pt(sin(a) * 40, -cos(a) * 40)]), width: Ink.detail * 0.7)
                }
            }
            f.shape(.oval(.zero, 5, 5), Ink.mustard)
        case .mug:
            let m = step(tip, direction, 6)
            let cup = Path.curve(pt(m.x - 6, m.y - 7), [(pt(m.x - 2, m.y - 8), pt(m.x + 3, m.y - 8), pt(m.x + 7, m.y - 7)), (pt(m.x + 6.5, m.y), pt(m.x + 6, m.y + 5), pt(m.x + 5, m.y + 7)), (pt(m.x + 1, m.y + 8), pt(m.x - 3, m.y + 8), pt(m.x - 5, m.y + 7)), (pt(m.x - 6, m.y + 3), pt(m.x - 6.5, m.y - 2), pt(m.x - 6, m.y - 7))])
            p.line(.curve(pt(m.x + 6, m.y - 3), [(pt(m.x + 12, m.y - 3), pt(m.x + 12, m.y + 4), pt(m.x + 5.5, m.y + 4))], close: false), width: Ink.detail * 1.2)
            p.shape(cup, Ink.tangerine)
            p.detail(.line([pt(m.x - 4, m.y - 2), pt(m.x + 5, m.y - 2.5)]), width: Ink.detail * 0.7)
            // Steam, two lazy curls.
            for dx in [-2.0, 3] {
                p.detail(.curve(pt(m.x + dx, m.y - 11), [(pt(m.x + dx - 3, m.y - 14), pt(m.x + dx + 3, m.y - 17), pt(m.x + dx, m.y - 21))], close: false), width: Ink.detail * 0.8)
            }
        case .none:
            p.shape(.oval(tip, 5.8, 5.8), Ink.ink)
        }
    }

    private static func marks(_ p: Pen, _ marks: Marks) {
        switch marks {
        case .none: break
        case .surprise:
            // Three short strokes of surprise above the head, uneven.
            for (from, to) in [(pt(124, 52), pt(133, 45)), (pt(128, 62), pt(139, 61)), (pt(117, 44), pt(119, 34))] {
                p.line(.line([from, to]), width: Ink.line * 0.9)
            }
        case .sparkle:
            for (center, size) in [(pt(128, 32), 9.0), (pt(140, 52), 6.0), (pt(56, 12), 6.5)] {
                p.shape(sparkle(center, size), Ink.mustard)
            }
        case .sweat:
            for (x, y, s) in [(137.0, 44.0, 1.0), (144, 56, 0.7)] {
                p.shape(.curve(pt(x, y), [(pt(x + 3 * s, y + 5 * s), pt(x + 5 * s, y + 8 * s), pt(x + 4 * s, y + 11 * s)), (pt(x + 3 * s, y + 14 * s), pt(x - 3 * s, y + 14 * s), pt(x - 3.5 * s, y + 11 * s)), (pt(x - 4 * s, y + 8 * s), pt(x - 2 * s, y + 4 * s), pt(x, y))]), Ink.cobaltLight)
            }
        case .steam:
            // Puffs rising from the shell: flustered.
            for (x, y, r) in [(40.0, 14.0, 5.0), (50, 8, 4), (30, 6, 3.5)] {
                p.shape(.blob([pt(x - r, y), pt(x - r * 0.4, y - r), pt(x + r * 0.6, y - r * 0.9), pt(x + r, y + r * 0.1), pt(x + r * 0.2, y + r), pt(x - r * 0.7, y + r * 0.8)]), Ink.card)
            }
        }
    }

    static func sparkle(_ c: CGPoint, _ r: CGFloat) -> Path {
        let k = r * 0.22
        return .curve(pt(c.x, c.y - r), [
            (pt(c.x + k, c.y - k), pt(c.x + k, c.y - k), pt(c.x + r, c.y)),
            (pt(c.x + k, c.y + k), pt(c.x + k, c.y + k), pt(c.x, c.y + r * 1.1)),
            (pt(c.x - k, c.y + k), pt(c.x - k, c.y + k), pt(c.x - r * 0.85, c.y)),
            (pt(c.x - k, c.y - k), pt(c.x - k, c.y - k), pt(c.x, c.y - r)),
        ])
    }

    // MARK: Rolled up

    /// Roly rolled into a ball: asleep when still, the loader when rolling.
    private static func ball(_ pen: Pen, rolling: CGFloat?, hop: CGFloat) {
        let center = pt(64, 74 - hop - (rolling.map { abs(sin($0)) * 1.5 } ?? 0))
        ground(pen, width: 56 - hop * 2, center: 64)
        let shell = Path.blob([
            pt(center.x - 27, center.y + 2), pt(center.x - 22, center.y - 20), pt(center.x + 2, center.y - 28),
            pt(center.x + 24, center.y - 16), pt(center.x + 27, center.y + 8), pt(center.x + 12, center.y + 27),
            pt(center.x - 12, center.y + 27),
        ])
        let spin = rolling ?? 0
        pen.shape(shell, Ink.cobalt)
        pen.halftone(.oval(pt(center.x + 16, center.y + 20), 58, 34), inside: shell, Ink.cobaltDeep, toward: pt(center.x + 20, center.y + 26), spacing: 3.8)
        pen.inside(shell) { inner in
            let turned = inner.moved(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: spin).translatedBy(x: -center.x, y: -center.y))
            for offset in [-15.0, -5, 5, 15] {
                turned.detail(.curve(pt(center.x + offset - 12, center.y + 30), [(pt(center.x + offset + 8, center.y + 8), pt(center.x + offset + 8, center.y - 8), pt(center.x + offset - 6, center.y - 30))], close: false))
            }
            inner.context.stroke(.curve(pt(center.x - 18, center.y - 10), [(pt(center.x - 14, center.y - 18), pt(center.x - 8, center.y - 21), pt(center.x - 2, center.y - 22))], close: false),
                                 with: .color(Ink.card.opacity(0.85)), style: Pen.round(Ink.detail * 1.2))
        }
        if rolling == nil {
            // Asleep: a scarf tail out of the top, the nose and one shut eye peeking from the gap.
            pen.shape(.curve(pt(center.x + 2, center.y - 26), [(pt(center.x - 4, center.y - 34), pt(center.x - 13, center.y - 37), pt(center.x - 20, center.y - 33)), (pt(center.x - 13, center.y - 30), pt(center.x - 6, center.y - 26), pt(center.x + 1, center.y - 22))]), Ink.mustard)
            let face = Path.blob([pt(center.x + 9, center.y + 2), pt(center.x + 16, center.y - 8), pt(center.x + 28, center.y - 2), pt(center.x + 27, center.y + 12), pt(center.x + 16, center.y + 17)])
            pen.shape(face, Ink.cobaltLight)
            pen.detail(.curve(pt(center.x + 13, center.y + 1), [(pt(center.x + 14.5, center.y + 4), pt(center.x + 18, center.y + 4), pt(center.x + 19.5, center.y + 1))], close: false), width: Ink.line * 0.8)
            pen.shape(.blob([pt(center.x + 24, center.y + 5), pt(center.x + 29, center.y + 3), pt(center.x + 32, center.y + 8), pt(center.x + 28, center.y + 12), pt(center.x + 24, center.y + 10)]), Ink.coral)
            for (corner, size) in [(pt(center.x + 28, center.y - 36), 8.0), (pt(center.x + 41, center.y - 48), 6.0)] {
                pen.line(.line([corner, pt(corner.x + size, corner.y), pt(corner.x, corner.y + size), pt(corner.x + size, corner.y + size)]), width: Ink.line * 0.85)
            }
        } else {
            // Rolling: the nose comes round with the shell.
            let nose = pt(center.x + cos(spin - .pi / 2) * 25, center.y + sin(spin - .pi / 2) * 25)
            pen.shape(.oval(nose, 9, 8), Ink.coral)
        }
    }

    // MARK: The dust ball

    /// What a scan gathers: a lumpy ball of lint with scraps sticking out. `roll` turns it.
    static func dustBall(_ p: Pen, center c: CGPoint, radius r: CGFloat, roll: CGFloat) {
        let turned = p.moved(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: roll).translatedBy(x: -c.x, y: -c.y))
        let shape = Stage.lump(c, r, seed: 0)
        // A torn scrap of a document and a cobalt chip stick out of the lint.
        let scrap = Path.curve(pt(c.x - r * 0.2, c.y - r * 0.6), [(pt(c.x - r * 0.1, c.y - r * 1.1), pt(c.x - r * 0.1, c.y - r * 1.1), pt(c.x + r * 0.45, c.y - r * 1.3)), (pt(c.x + r * 0.55, c.y - r * 0.9), pt(c.x + r * 0.55, c.y - r * 0.9), pt(c.x + r * 0.5, c.y - r * 0.5))])
        turned.shape(scrap, Ink.card)
        turned.shape(.curve(pt(c.x + r * 0.7, c.y + r * 0.2), [(pt(c.x + r * 1.2, c.y + r * 0.1), pt(c.x + r * 1.2, c.y + r * 0.1), pt(c.x + r * 1.25, c.y + r * 0.45)), (pt(c.x + r * 1.0, c.y + r * 0.7), pt(c.x + r * 1.0, c.y + r * 0.7), pt(c.x + r * 0.7, c.y + r * 0.2))]), Ink.coral)
        turned.shape(shape, Ink.lint)
        turned.hatch(.oval(pt(c.x + r * 0.5, c.y + r * 0.7), r * 2, r * 1.2), inside: shape, spacing: 2.6)
        turned.inside(shape) { inner in
            inner.detail(.curve(pt(c.x - r * 0.75, c.y - r * 0.1), [(pt(c.x - r * 0.45, c.y - r * 0.25), pt(c.x - r * 0.2, c.y - r * 0.05), pt(c.x + r * 0.15, c.y - r * 0.3))], close: false))
            inner.detail(.line([pt(c.x + r * 0.35, c.y - r * 0.55), pt(c.x + r * 0.6, c.y - r * 0.4)]))
        }
    }
}
