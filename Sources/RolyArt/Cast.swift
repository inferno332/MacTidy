// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The supporting cast. Each has a silhouette of its own, so none reads as Roly in another colour:
/// tall and thin (Hal), squat and wide (Volt), long and low (Ottilie), and small fuzzy clutter.
/// Each is drawn from its feet: x = 0 is its middle, y = 0 the ground it stands on.
enum Cast {
    // MARK: Clutter

    /// What a scan finds. Three kinds, so a pile of caches does not look like a pile of logs.
    enum Clutter: Int, CaseIterable { case fuzz, scrap, crumb }

    /// A clutter creature `size` units across. They are harmless, a little smug, and easily caught.
    static func clutter(_ p: Pen, _ kind: Clutter, size r: CGFloat, look: CGFloat = 0.6, seed: Int = 0, scared: Bool = false) {
        switch kind {
        case .fuzz: fuzz(p, r: r, look: look, seed: seed, scared: scared)
        case .scrap: scrap(p, r: r, look: look, seed: seed, scared: scared)
        case .crumb: crumb(p, r: r, look: look, seed: seed, scared: scared)
        }
    }

    /// A ball of lint on two thin legs, hair sticking out all round, one eye bigger than the other.
    private static func fuzz(_ p: Pen, r: CGFloat, look: CGFloat, seed: Int, scared: Bool) {
        let c = pt(0, -r - 5)
        p.line(.line([pt(-r * 0.3, c.y + r * 0.8), pt(-r * 0.45, 0)]), width: Ink.detail)
        p.line(.line([pt(r * 0.3, c.y + r * 0.8), pt(r * 0.38, 0)]), width: Ink.detail)
        // Hair first, so the body covers its roots.
        for k in 0..<11 {
            let a = CGFloat(k) / 11 * 2 * .pi + CGFloat(seed) * 0.4
            guard sin(a) < 0.55 else { continue }
            let reach = r * (1.22 + CGFloat((k * 7 + seed) % 4) * 0.08)
            p.line(.line([pt(c.x + cos(a) * r * 0.8, c.y + sin(a) * r * 0.8), pt(c.x + cos(a + 0.12) * reach, c.y + sin(a + 0.12) * reach)]), width: Ink.detail * 0.9)
        }
        let body = Stage.lump(c, r, seed: seed)
        p.shape(body, Ink.lint)
        p.hatch(.oval(pt(c.x + r * 0.5, c.y + r * 0.75), r * 2.1, r * 1.2), inside: body, spacing: 2.8)
        eyes(p, at: pt(c.x, c.y - r * 0.15), r: r, look: look, scared: scared, sizes: (0.36, 0.5))
        if scared { p.detail(.oval(pt(c.x + look * r * 0.15, c.y + r * 0.45), r * 0.22, r * 0.28), width: Ink.detail * 0.8) }
    }

    /// A crumpled page: jagged, folded, with a toothy grin. It sits; it has no legs.
    private static func scrap(_ p: Pen, r: CGFloat, look: CGFloat, seed: Int, scared: Bool) {
        let c = pt(0, -r * 0.92)
        let corners: [CGFloat] = [1.0, 0.78, 1.08, 0.82, 1.0, 0.74, 1.12, 0.86, 0.95]
        var points: [CGPoint] = []
        for (k, scale) in corners.enumerated() {
            let a = CGFloat(k) / CGFloat(corners.count) * 2 * .pi + CGFloat(seed % 3) * 0.3
            points.append(pt(c.x + cos(a) * r * scale, c.y + sin(a) * r * scale * 0.9))
        }
        var page = Path()
        page.addLines(points)
        page.closeSubpath()
        p.shape(page, Ink.card)
        p.inside(page) { inner in
            inner.detail(.line([points[1], pt(c.x - r * 0.1, c.y + r * 0.1), points[5]]), width: Ink.detail * 0.8)
            inner.detail(.line([pt(c.x - r * 0.1, c.y + r * 0.1), points[7]]), width: Ink.detail * 0.8)
            // A few ruled lines of whatever it once said.
            for k in 0..<3 {
                let y = c.y - r * 0.5 + CGFloat(k) * r * 0.22
                inner.context.stroke(.line([pt(c.x + r * 0.15, y), pt(c.x + r * 0.7, y - r * 0.08)]), with: .color(Ink.cobalt.opacity(0.55)), style: Pen.round(Ink.detail * 0.7))
            }
        }
        eyes(p, at: pt(c.x - r * 0.12, c.y - r * 0.1), r: r * 0.9, look: look, scared: scared, sizes: (0.42, 0.42))
        if scared {
            p.shape(.oval(pt(c.x - r * 0.1, c.y + r * 0.45), r * 0.3, r * 0.32), Ink.ink)
        } else {
            let mouth = Path.curve(pt(c.x - r * 0.45, c.y + r * 0.32), [(pt(c.x - r * 0.2, c.y + r * 0.5), pt(c.x + r * 0.15, c.y + r * 0.5), pt(c.x + r * 0.35, c.y + r * 0.3)), (pt(c.x + r * 0.1, c.y + r * 0.62), pt(c.x - r * 0.25, c.y + r * 0.62), pt(c.x - r * 0.45, c.y + r * 0.32))])
            p.exact.shape(mouth, Ink.card)
            p.detail(.line([pt(c.x - r * 0.15, c.y + r * 0.38), pt(c.x - r * 0.16, c.y + r * 0.52)]), width: Ink.detail * 0.6)
            p.detail(.line([pt(c.x + r * 0.08, c.y + r * 0.38), pt(c.x + r * 0.08, c.y + r * 0.52)]), width: Ink.detail * 0.6)
        }
    }

    /// A cache crumb: a mustard chip full of holes on stubby legs, brows raised, pleased with itself.
    private static func crumb(_ p: Pen, r: CGFloat, look: CGFloat, seed: Int, scared: Bool) {
        let c = pt(0, -r - 3)
        for dx in [-0.4, 0.35] { p.line(.line([pt(r * dx, c.y + r * 0.7), pt(r * dx * 1.1, 0)]), width: Ink.line * 0.8) }
        let chip = Path.blob([pt(c.x - r, c.y - r * 0.55), pt(c.x - r * 0.2, c.y - r * 1.05), pt(c.x + r * 0.95, c.y - r * 0.7),
                              pt(c.x + r * 1.05, c.y + r * 0.5), pt(c.x + r * 0.1, c.y + r * 0.95), pt(c.x - r * 0.95, c.y + r * 0.6)])
        p.shape(chip, Ink.mustard)
        p.halftone(.oval(pt(c.x + r * 0.7, c.y + r * 0.7), r * 2.2, r * 1.6), inside: chip, Ink.mustardDeep, toward: pt(c.x + r, c.y + r), spacing: 3.2, size: 1.4)
        for (dx, dy, s) in [(-0.6, 0.45, 0.16), (0.55, -0.55, 0.13), (0.62, 0.42, 0.11)] {
            p.fill(.oval(pt(c.x + r * dx, c.y + r * dy), r * s * 2, r * s * 1.7), Ink.mustardDeep)
        }
        eyes(p, at: pt(c.x - r * 0.05, c.y - r * 0.18), r: r, look: look, scared: scared, sizes: (0.4, 0.4))
        if !scared {
            p.line(.line([pt(c.x - r * 0.6, c.y - r * 0.62), pt(c.x - r * 0.25, c.y - r * 0.72)]), width: Ink.detail)
            p.line(.line([pt(c.x + r * 0.15, c.y - r * 0.74), pt(c.x + r * 0.5, c.y - r * 0.66)]), width: Ink.detail)
            p.detail(.curve(pt(c.x - r * 0.25, c.y + r * 0.35), [(pt(c.x - r * 0.05, c.y + r * 0.5), pt(c.x + r * 0.2, c.y + r * 0.45), pt(c.x + r * 0.3, c.y + r * 0.28))], close: false))
        }
    }

    private static func eyes(_ p: Pen, at c: CGPoint, r: CGFloat, look: CGFloat, scared: Bool, sizes: (CGFloat, CGFloat)) {
        let gap = r * 0.36
        for (dx, s) in [(-gap, sizes.0), (gap, sizes.1)] {
            let e = max(r * s, 3)
            let center = pt(c.x + dx + look * r * 0.1, c.y)
            p.exact.shape(.oval(center, e, e * (scared ? 1.25 : 1.1)), Ink.card)
            p.exact.fill(.oval(pt(center.x + look * e * 0.22, center.y + (scared ? -e * 0.15 : e * 0.05)), e * 0.5, e * 0.55), Ink.ink)
        }
    }

    // MARK: Hal, the heron porter (Uninstall Apps)

    /// Hal sees apps off: long legs bent the wrong way, a coral porter's cap, a beak like a letter opener.
    /// `waving` raises a flag for a departure; `t` drives it while one is under way.
    static func heron(_ p: Pen, waving: Bool, t: Double? = nil) {
        let flap = t.map { CGFloat(sin($0 * 7)) * 10 } ?? 0
        // Legs: thin, knees bending back, three toes each.
        for (hip, knee, foot) in [(pt(-3, -50), pt(-10, -26), pt(-4, 0)), (pt(5, -50), pt(10, -27), pt(9, 0))] {
            p.line(.curve(hip, [(pt(hip.x - 2, hip.y + 8), knee, knee), (pt(knee.x + 1, knee.y + 8), pt(foot.x, foot.y - 6), foot)], close: false), width: Ink.line * 0.85)
            p.line(.line([pt(foot.x - 6, 0), pt(foot.x, 0), pt(foot.x + 6, 0.5)]), width: Ink.line * 0.8)
        }
        // Tail feathers, then the body: a teardrop leaning forward.
        p.shape(.blob([pt(-26, -54), pt(-34, -44), pt(-28, -46), pt(-22, -50)]), Ink.mintDeep)
        let body = Path.blob([pt(-24, -56), pt(-14, -76), pt(6, -80), pt(18, -70), pt(16, -54), pt(0, -46), pt(-16, -48)])
        p.shape(body, Ink.mint)
        p.hatch(.oval(pt(4, -46), 50, 22), inside: body, spacing: 3.2)
        // The porter's sash, with a buckle.
        p.inside(body) { inner in
            inner.context.fill(Path.line([pt(-20, -76), pt(-12, -79), pt(20, -50), pt(12, -47)]), with: .color(Ink.coral))
        }
        p.shape(.oval(pt(2, -63), 6, 6), Ink.mustard)
        // The neck: one long S, drawn as a tube.
        Stage.tube(p, .curve(pt(10, -72), [(pt(18, -84), pt(4, -94), pt(12, -106))], close: false), width: 8, Ink.mint)
        // Head, beak, eye, cap.
        let head = Path.blob([pt(4, -108), pt(10, -116), pt(20, -116), pt(25, -108), pt(20, -101), pt(9, -101)])
        p.shape(.curve(pt(22, -111), [(pt(32, -110), pt(42, -108), pt(52, -103)), (pt(42, -103), pt(32, -103), pt(22, -104))]), Ink.mustard)
        p.shape(head, Ink.mint)
        p.exact.shape(.oval(pt(17, -109), 7, 7.5), Ink.card)
        p.exact.fill(.oval(pt(18.6, -108.6), 3.2, 3.6), Ink.ink)
        p.line(.line([pt(13, -115.5), pt(21, -114)]), width: Ink.line * 0.9)
        let cap = Path.blob([pt(5, -114), pt(7, -125), pt(18, -128), pt(23, -121), pt(22, -114)])
        p.shape(cap, Ink.coral)
        p.shape(.blob([pt(16, -116), pt(26, -117), pt(31, -114), pt(24, -112.5)]), Ink.navy)
        // A wing: folded at the side, or up with a flag for a departure.
        if waving {
            let shoulder = pt(-2, -68)
            let wing = p.moved(CGAffineTransform(translationX: shoulder.x, y: shoulder.y).rotated(by: (-30 + flap) * .pi / 180))
            wing.line(.line([pt(0, 0), pt(-4, -34)]), width: Ink.detail)
            let flag = Path.curve(pt(-4, -34), [(pt(-14, -35), pt(-20, -30), pt(-28, -32)), (pt(-24, -26), pt(-24, -22), pt(-27, -17)), (pt(-18, -18), pt(-12, -21), pt(-4, -20))])
            wing.shape(flag, Ink.mustard)
            wing.shape(.blob([pt(-8, 2), pt(-2, -8), pt(6, -6), pt(4, 6)]), Ink.mintDeep)
        } else {
            p.shape(.blob([pt(-18, -64), pt(-4, -72), pt(8, -66), pt(4, -56), pt(-10, -54)]), Ink.mintDeep)
        }
    }

    // MARK: Volt, the frog engineer (Processes)

    /// Volt minds the machines: squat and wide, a hard hat too small for him, a wrench too big.
    /// `alarm` 0...1 is how hard the busiest machine is working.
    static func frog(_ p: Pen, alarm: CGFloat) {
        let alarmed = alarm > 0.8
        // Feet, splayed.
        for x in [-18.0, 16] {
            p.shape(.blob([pt(x - 9, 0), pt(x - 4, -5), pt(x + 6, -5), pt(x + 11, 0)]), Ink.tangerine)
        }
        let body = Path.blob([pt(-28, -4), pt(-32, -26), pt(-22, -44), pt(0, -49), pt(22, -44), pt(32, -26), pt(28, -4), pt(0, -1)])
        p.shape(body, Ink.tangerine)
        // Overalls over the lower half, with one button.
        p.inside(body) { inner in
            let bib = Path.blob([pt(-34, -18), pt(-14, -22), pt(14, -22), pt(34, -18), pt(34, 4), pt(-34, 4)])
            inner.shape(bib, Ink.navy)
            inner.halftone(Path(CGRect(x: -40, y: -24, width: 80, height: 30)), inside: bib, Ink.ink.opacity(0.7), toward: pt(30, 4), spacing: 3.4, size: 1.3)
        }
        p.shape(.oval(pt(-12, -14), 5, 5), Ink.mustard)
        p.hatch(.oval(pt(20, -30), 30, 34), inside: body, spacing: 3.2)
        // Eyes up on top, bulging.
        for (x, size) in [(-14.0, 15.0), (13, 17)] {
            let dome = Path.oval(pt(x, -48), size, size * (alarmed ? 1.05 : 0.92))
            p.shape(dome, Ink.tangerine)
            p.exact.shape(.oval(pt(x, -48), size * 0.66, size * (alarmed ? 0.74 : 0.6)), Ink.card)
            p.exact.fill(.oval(pt(x + (alarmed ? 0 : 1.5), -47.5), size * 0.3, size * 0.34), Ink.ink)
            if !alarmed {
                p.inside(dome) { inner in inner.context.fill(Path(CGRect(x: x - size, y: -48 - size, width: size * 2, height: size * 0.62)), with: .color(Ink.tangerine)) }
                p.detail(.line([pt(x - size * 0.32, -48 - size * 0.37), pt(x + size * 0.32, -48 - size * 0.37)]), width: Ink.detail)
            }
        }
        // A hard hat, too small, perched between the eyes.
        let hat = p.moved(CGAffineTransform(translationX: 0, y: -52).rotated(by: -0.14))
        hat.shape(.curve(pt(-11, 0), [(pt(-11, -9), pt(-5, -13), pt(0, -13)), (pt(6, -13), pt(11, -9), pt(11, 0))]), Ink.mustard)
        hat.shape(.soft([pt(-15, -1), pt(16, -1.5), pt(16, 3), pt(-15, 3)], radius: 1.5), Ink.mustardDeep)
        hat.detail(.line([pt(0, -12), pt(0, -2)]))
        // The wide mouth.
        if alarmed {
            p.shape(.blob([pt(-14, -26), pt(0, -28), pt(14, -27), pt(9, -18), pt(-8, -18)]), Ink.ink)
            p.fill(.oval(pt(1, -20.5), 12, 3), Ink.coral)
        } else {
            p.detail(.curve(pt(-18, -27), [(pt(-8, -22), pt(8, -22), pt(19, -28))], close: false), width: Ink.line * 0.85)
        }
        // The wrench, held up in one hand.
        let hand = pt(30, -30)
        let wrench = p.moved(CGAffineTransform(translationX: hand.x, y: hand.y).rotated(by: (alarmed ? -0.7 : -0.25)))
        wrench.shape(.blob([pt(-2, 2), pt(2, -26), pt(6, -26), pt(4, 2)]), Ink.steel)
        wrench.shape(.blob([pt(-4, -24), pt(-6, -34), pt(-1, -32), pt(2, -28), pt(7, -32), pt(12, -34), pt(10, -24), pt(4, -22)]), Ink.steel)
        p.shape(.oval(hand, 9, 8), Ink.tangerine)
        if alarmed {
            for (x, y) in [(-34.0, -50.0), (-40, -38)] {
                p.shape(.curve(pt(x, y), [(pt(x + 2.5, y + 4), pt(x + 4, y + 6), pt(x + 3, y + 9)), (pt(x + 2, y + 11), pt(x - 3, y + 11), pt(x - 3.4, y + 9)), (pt(x - 4, y + 6), pt(x - 2, y + 3), pt(x, y))]), Ink.cobaltLight)
            }
        }
    }

    // MARK: Ottilie, the snail archivist (Disk Usage)

    /// Ottilie keeps the stores: a long low foot, eyes on stalks (one with a monocle), and a shell that is
    /// a coral spiral with three small boxes strapped on top. `searching` stretches the stalks up.
    static func snail(_ p: Pen, searching: Bool, t: Double? = nil) {
        let sway = t.map { CGFloat(sin($0 * 2.4)) * 4 } ?? 0
        // The slime trail behind her, a thin shine on the floor.
        p.context.stroke(.curve(pt(-70, -1), [(pt(-56, -3), pt(-46, 1), pt(-30, -1))], close: false), with: .color(Ink.cobaltLight.opacity(p.isShadow ? 0 : 0.9)), style: Pen.round(2.4))
        let foot = Path.blob([pt(-34, 0), pt(-30, -8), pt(0, -12), pt(26, -14), pt(38, -26), pt(46, -24), pt(46, -8), pt(40, 0)])
        p.shape(foot, Ink.cardDeep)
        p.hatch(Path(CGRect(x: -40, y: -6, width: 90, height: 8)), inside: foot, spacing: 3)
        // Eye stalks.
        let tips = searching ? [pt(42 + sway, -62), pt(56 + sway * 0.6, -56)] : [pt(40, -48), pt(54, -44)]
        for (index, tip) in tips.enumerated() {
            let base = pt(38 + CGFloat(index) * 6, -24)
            Stage.tube(p, .curve(base, [(pt(base.x, base.y - 12), pt(tip.x - 2, tip.y + 10), tip)], close: false), width: 4.5, Ink.cardDeep)
            p.exact.shape(.oval(tip, 9, 10), Ink.card)
            p.exact.fill(.oval(pt(tip.x + 1.6, tip.y + (searching ? -1.2 : 0.8)), 4, 4.4), Ink.ink)
            if index == 1 {
                p.exact.line(.oval(tip, 14, 14), width: Ink.detail)
                p.detail(.curve(pt(tip.x + 6, tip.y + 5), [(pt(tip.x + 8, tip.y + 12), pt(tip.x + 4, tip.y + 16), pt(tip.x + 6, tip.y + 22))], close: false), width: Ink.detail * 0.6)
            }
        }
        p.detail(.curve(pt(40, -18), [(pt(43, -15), pt(47, -15), pt(49, -18))], close: false))
        // The shell: a spiral, a little lopsided.
        let shell = Path.blob([pt(-30, -10), pt(-34, -34), pt(-16, -52), pt(10, -50), pt(24, -32), pt(18, -12), pt(-4, -8)])
        p.shape(shell, Ink.coral)
        p.halftone(.oval(pt(12, -12), 50, 30), inside: shell, Ink.coralDeep, toward: pt(18, -8), spacing: 3.6)
        p.inside(shell) { inner in
            var spiral = Path()
            let c = pt(-4, -30)
            spiral.move(to: c)
            for k in 1...44 {
                let a = CGFloat(k) * 0.32, r = CGFloat(k) * 0.52
                spiral.addLine(to: pt(c.x + cos(a) * r, c.y + sin(a) * r * 0.92))
            }
            inner.detail(spiral)
        }
        // Three boxes strapped to the top of the shell.
        for (x, y, w, h, color) in [(-22.0, -52.0, 18.0, 13.0, Ink.kraft), (-4, -54, 16, 16, Ink.mustard), (-14, -66, 14, 11, Ink.cobaltLight)] {
            p.shape(.blob([pt(x, y), pt(x + w * 0.5, y - 0.6), pt(x + w, y), pt(x + w + 0.4, y + h * 0.5), pt(x + w, y + h), pt(x + w * 0.5, y + h + 0.4), pt(x, y + h), pt(x - 0.3, y + h * 0.5)]), color)
        }
        p.line(.curve(pt(-26, -42), [(pt(-14, -46), pt(2, -48), pt(14, -44))], close: false), width: Ink.detail)
    }
}
