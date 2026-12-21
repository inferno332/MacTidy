// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// One object per module: what that page looks after, drawn in Roly's line. 100 × 100 units, ground at y = 92.
public enum ArtObject: String, CaseIterable, Sendable {
    /// Clean Up: the ball of lint a scan gathers.
    case dustBall
    /// Uninstall Apps: a taped box with an app tile poking out.
    case box
    /// Disk Usage: a drawer stuffed too full.
    case drawer
    /// History: an open ledger with ticks.
    case ledger
    /// Processes: a wind-up key, still turning.
    case windUpKey
    /// Startup Items: an alarm clock.
    case alarmClock
    /// Updates: a parcel tied with string.
    case parcel
    /// Maintenance: an oil can.
    case oilCan
    /// Tools: a toolbox.
    case toolbox
}

enum Objects {
    static let canvas = CGSize(width: 100, height: 100)

    static func draw(_ object: ArtObject, t: Double, in p: Pen) {
        switch object {
        case .dustBall: dustBall(p)
        case .box: box(p)
        case .drawer: drawer(p)
        case .ledger: ledger(p)
        case .windUpKey: windUpKey(p, turn: t)
        case .alarmClock: alarmClock(p)
        case .parcel: parcel(p)
        case .oilCan: oilCan(p)
        case .toolbox: toolbox(p)
        }
    }

    private static func ground(_ p: Pen, _ center: CGFloat, _ width: CGFloat) {
        guard p.isShadow, p.spread == 0 else { return }
        p.context.fill(.oval(pt(center - Ink.shadowOffset.width, 92.5 - Ink.shadowOffset.height), width, 7), with: .color(.black))
    }

    private static func dustBall(_ p: Pen) {
        ground(p, 50, 70)
        Roly.dustBall(p, center: pt(48, 60), radius: 28, roll: -0.25)
        // Crumbs it dropped on the way.
        p.shape(.curve(pt(83, 88), [(pt(86, 85), pt(90, 86), pt(89, 89)), (pt(88, 92), pt(84, 92), pt(83, 88))]), Ink.lint)
        p.shape(.oval(pt(14, 88), 5, 4.5), Ink.lint)
    }

    private static func box(_ p: Pen) {
        ground(p, 50, 82)
        // The app tile, tipped out of the box.
        let tile = Path.soft([pt(40, 12), pt(66, 9), pt(70, 36), pt(44, 40)], radius: 7)
        p.shape(tile, Ink.cobalt)
        p.shade(Path(CGRect(x: 30, y: 30, width: 50, height: 12)).applying(CGAffineTransform(rotationAngle: -0.1)), inside: tile, Ink.cobaltDeep)
        p.shape(.oval(pt(55, 23), 12, 12), Ink.card)
        // Back flap, box body, front flap hanging open.
        p.shape(.soft([pt(20, 40), pt(34, 26), pt(76, 24), pt(82, 40)], radius: 2.5), Ink.kraftDeep)
        let front = Path.soft([pt(16, 42), pt(84, 40), pt(81, 90), pt(20, 91)], radius: 3)
        p.shape(front, Ink.kraft)
        p.shade(Path(CGRect(x: 62, y: 30, width: 30, height: 70)), inside: front, Ink.kraftDeep)
        p.shape(.soft([pt(16, 42), pt(84, 40), pt(88, 52), pt(12, 55)], radius: 2), Ink.kraft)
        // Tape across the front, half peeled.
        p.shape(.soft([pt(44, 52), pt(56, 51.6), pt(56.5, 70), pt(51, 76), pt(44.5, 72)], radius: 1.5), Ink.card)
        p.detail(.line([pt(26, 82), pt(36, 81.6)]))
    }

    private static func drawer(_ p: Pen) {
        ground(p, 46, 84)
        // The cabinet, then the drawer pulled out towards us.
        let cabinet = Path.soft([pt(12, 28), pt(62, 26), pt(64, 91), pt(10, 92)], radius: 3)
        p.shape(cabinet, Ink.steel)
        p.shade(Path(CGRect(x: 46, y: 20, width: 30, height: 80)), inside: cabinet, Color(hex: 0x7C859A))
        p.detail(.line([pt(13, 60), pt(63, 59)]))
        p.shape(.soft([pt(30, 74), pt(44, 74), pt(44, 79), pt(30, 79)], radius: 2), Ink.ink)
        // Papers bursting up out of the drawer.
        p.shape(.soft([pt(30, 8), pt(54, 13), pt(48, 44), pt(24, 40)], radius: 2), Ink.card)
        p.detail(.line([pt(32, 18), pt(46, 21)]))
        p.detail(.line([pt(31, 25), pt(44, 27.6)]))
        p.shape(.soft([pt(52, 12), pt(76, 7), pt(80, 40), pt(56, 44)], radius: 2), Ink.marigold)
        p.shape(.soft([pt(40, 20), pt(64, 20), pt(66, 46), pt(38, 46)], radius: 2), Ink.cobaltLight)
        let drawer = Path.soft([pt(24, 38), pt(90, 36), pt(86, 60), pt(20, 62)], radius: 3)
        p.shape(drawer, Ink.steel)
        p.shade(Path(CGRect(x: 10, y: 52, width: 90, height: 20)), inside: drawer, Color(hex: 0x7C859A))
        p.shape(.soft([pt(48, 46), pt(64, 45.5), pt(64, 51), pt(48, 51.5)], radius: 2), Ink.ink)
    }

    private static func ledger(_ p: Pen) {
        ground(p, 50, 88)
        let left = Path.curve(pt(50, 30), [(pt(38, 24), pt(22, 24), pt(8, 30)), (pt(8, 52), pt(9, 70), pt(10, 86)), (pt(24, 81), pt(38, 81), pt(50, 87))])
        let right = Path.curve(pt(50, 30), [(pt(62, 24), pt(78, 23), pt(92, 28)), (pt(92, 50), pt(91, 68), pt(90, 85)), (pt(76, 80), pt(62, 80), pt(50, 87))])
        p.shape(.soft([pt(6, 34), pt(94, 32), pt(93, 90), pt(7, 91)], radius: 4), Ink.tomato)
        p.shape(left, Ink.card)
        p.shape(right, Ink.card)
        p.shade(Path(CGRect(x: 40, y: 20, width: 10, height: 80)), inside: left, Color(hex: 0xEADFC8))
        for row in 0..<4 {
            let y = 40 + CGFloat(row) * 10
            p.detail(.line([pt(16, y), pt(42, y + 1)]), width: Ink.detail * 0.8)
            p.detail(.line([pt(66, y), pt(84, y - 0.5)]), width: Ink.detail * 0.8)
            // Ticks for each batch moved; the last row still open.
            if row < 3 { p.detail(.line([pt(57, y - 1), pt(59.5, y + 2), pt(63.5, y - 4)])) }
        }
        // A pencil resting across the page.
        let pencil = Path.soft([pt(56, 72), pt(88, 56), pt(91, 61), pt(59, 77)], radius: 1.5)
        p.shape(pencil, Ink.marigold)
        p.shape(.curve(pt(56, 72), [(pt(53, 76), pt(51, 79), pt(50, 80)), (pt(53, 80), pt(56, 79), pt(59, 77))]), Ink.card)
        p.shape(.soft([pt(85, 57.5), pt(88, 56), pt(91, 61), pt(88, 62.5)], radius: 1), Ink.tomato)
    }

    private static func windUpKey(_ p: Pen, turn: Double) {
        ground(p, 50, 50)
        // Motion lines say it is turning, even when still.
        p.line(.curve(pt(14, 34), [(pt(10, 44), pt(11, 54), pt(16, 62))], close: false))
        p.line(.curve(pt(86, 34), [(pt(90, 44), pt(89, 54), pt(84, 62))], close: false))
        let squash = CGFloat(abs(cos(turn * 2)) * 0.75 + 0.25)
        let spin = p.moved(CGAffineTransform(translationX: 50, y: 0).scaledBy(x: squash, y: 1).translatedBy(x: -50, y: 0))
        let bow = Path.curve(pt(46, 46), [
            (pt(34, 50), pt(20, 44), pt(20, 30)), (pt(20, 16), pt(36, 14), pt(46, 24)),
            (pt(48, 20), pt(52, 20), pt(54, 24)), (pt(64, 13), pt(81, 15), pt(80, 30)),
            (pt(80, 44), pt(66, 50), pt(54, 46)),
        ])
        spin.shape(bow, Ink.marigold)
        spin.shade(.oval(pt(50, 52), 80, 24), inside: bow, Ink.marigoldDeep)
        spin.shape(.oval(pt(31.5, 31), 9, 10), Color(hex: 0xFBF4E4))
        spin.shape(.oval(pt(68.5, 31), 9, 10), Color(hex: 0xFBF4E4))
        p.shape(.soft([pt(45, 45), pt(55, 45), pt(56, 90), pt(44, 90)], radius: 2.5), Ink.steel)
        for y in [58.0, 68, 78] { p.detail(.line([pt(45, y), pt(55.5, y + 1)])) }
    }

    private static func alarmClock(_ p: Pen) {
        ground(p, 50, 70)
        // Bells and hammer behind the face.
        p.shape(.curve(pt(16, 30), [(pt(14, 18), pt(26, 10), pt(36, 16)), (pt(28, 20), pt(22, 26), pt(16, 30))]), Ink.tomato)
        p.shape(.curve(pt(84, 30), [(pt(86, 18), pt(74, 10), pt(64, 16)), (pt(72, 20), pt(78, 26), pt(84, 30))]), Ink.tomato)
        p.line(.line([pt(50, 18), pt(50, 10)]))
        p.shape(.oval(pt(50, 9), 7, 5), Ink.ink)
        // Legs.
        p.line(.line([pt(30, 80), pt(22, 91)]))
        p.line(.line([pt(70, 80), pt(78, 91)]))
        let body = Path.curve(pt(50, 18), [(pt(72, 17), pt(86, 34), pt(85, 52)), (pt(84, 72), pt(68, 86), pt(50, 86)), (pt(30, 86), pt(15, 71), pt(15, 52)), (pt(15, 32), pt(30, 18), pt(50, 18))])
        p.shape(body, Ink.tomato)
        p.shade(.oval(pt(64, 74), 70, 40), inside: body, Color(hex: 0xC94529))
        let face = Path.oval(pt(50, 52), 52, 50)
        p.shape(face, Ink.card)
        for angle in stride(from: 0.0, to: 360, by: 90) {
            let r = angle * .pi / 180
            p.detail(.line([pt(50 + sin(r) * 19, 52 - cos(r) * 19), pt(50 + sin(r) * 22, 52 - cos(r) * 22)]))
        }
        // Ten to seven: time to start.
        p.line(.line([pt(50, 52), pt(41, 42)]))
        p.line(.line([pt(50, 52), pt(50, 61)]), width: Ink.line * 1.1)
        p.shape(.oval(pt(50, 52), 5, 5), Ink.ink)
    }

    private static func parcel(_ p: Pen) {
        ground(p, 50, 84)
        let top = Path.soft([pt(14, 38), pt(52, 28), pt(88, 36), pt(50, 47)], radius: 3)
        let left = Path.soft([pt(14, 38), pt(50, 47), pt(50, 92), pt(15, 82)], radius: 2.5)
        let right = Path.soft([pt(50, 47), pt(88, 36), pt(86, 80), pt(50, 92)], radius: 2.5)
        p.shape(left, Ink.kraft)
        p.shape(right, Ink.kraftDeep)
        p.shape(top, Color(hex: 0xE6BD86))
        // String crossing the top and down the sides.
        p.detail(.line([pt(31, 33), pt(69, 42.5)]))
        p.detail(.line([pt(71, 32), pt(32, 43)]))
        p.detail(.line([pt(32, 43), pt(32.5, 87)]))
        p.detail(.line([pt(69, 42), pt(68, 86)]))
        // The bow.
        p.shape(.curve(pt(51, 37), [(pt(40, 24), pt(30, 28), pt(36, 36)), (pt(40, 40), pt(46, 39), pt(51, 37))]), Ink.tomato)
        p.shape(.curve(pt(51, 37), [(pt(60, 22), pt(72, 26), pt(66, 35)), (pt(62, 40), pt(56, 39), pt(51, 37))]), Ink.tomato)
        p.shape(.oval(pt(51, 37), 7, 6), Ink.tomato)
        // A tag with an arrow: new version inside.
        p.line(.curve(pt(68, 47), [(pt(72, 52), pt(74, 56), pt(73, 60))], close: false), width: Ink.detail)
        let tag = Path.soft([pt(66, 60), pt(80, 58), pt(82, 76), pt(68, 78)], radius: 2)
        p.shape(tag, Ink.card)
        p.detail(.line([pt(74, 63), pt(75, 73)]))
        p.detail(.line([pt(71, 69.5), pt(75, 73.5), pt(78.5, 69)]))
    }

    private static func oilCan(_ p: Pen) {
        ground(p, 46, 72)
        // The spout, long and a little crooked, with a drop about to fall.
        let spout = Path.curve(pt(58, 46), [(pt(70, 38), pt(80, 26), pt(90, 14)), (pt(92, 16), pt(93, 17), pt(93, 19)), (pt(84, 30), pt(74, 42), pt(62, 52))])
        p.shape(spout, Ink.steel)
        p.shape(.curve(pt(93, 24), [(pt(96, 29), pt(97, 32), pt(95, 34)), (pt(93, 36), pt(90, 35), pt(90, 32)), (pt(90, 29), pt(91, 27), pt(93, 24))]), Ink.marigold)
        // Handle.
        p.line(.curve(pt(20, 52), [(pt(6, 52), pt(6, 74), pt(20, 74))], close: false), width: Ink.line * 2)
        p.line(.curve(pt(20, 52), [(pt(6, 52), pt(6, 74), pt(20, 74))], close: false))
        let can = Path.curve(pt(20, 90), [(pt(16, 74), pt(18, 58), pt(30, 48)), (pt(36, 44), pt(56, 44), pt(64, 50)), (pt(74, 60), pt(74, 78), pt(70, 90)), (pt(52, 93), pt(36, 93), pt(20, 90))])
        p.shape(can, Ink.mint)
        p.shade(Path(CGRect(x: 52, y: 40, width: 30, height: 60)), inside: can, Color(hex: 0x3FA582))
        p.shape(.soft([pt(36, 38), pt(56, 38), pt(57, 47), pt(35, 47)], radius: 2), Ink.steel)
        p.shape(.soft([pt(28, 64), pt(64, 63), pt(65, 78), pt(27, 78)], radius: 3), Ink.card)
        p.shape(.oval(pt(46, 70.5), 7, 7), Ink.marigold)
    }

    private static func toolbox(_ p: Pen) {
        ground(p, 50, 88)
        // Tools sticking up out of the open lid.
        p.shape(.soft([pt(30, 10), pt(36, 9), pt(38, 46), pt(31, 46)], radius: 2), Ink.marigold)
        p.shape(.soft([pt(31, 36), pt(38, 35.5), pt(39, 50), pt(32, 50)], radius: 1.5), Ink.ink)
        let wrench = Path.curve(pt(60, 46), [(pt(62, 34), pt(64, 22), pt(64, 18)), (pt(57, 16), pt(55, 8), pt(60, 4)), (pt(61, 9), pt(65, 11), pt(68, 9)), (pt(71, 12), pt(71, 18), pt(69, 20)), (pt(68, 26), pt(67, 36), pt(67, 46))])
        p.shape(wrench, Ink.steel)
        // The box with its handle.
        p.line(.curve(pt(36, 40), [(pt(36, 26), pt(64, 26), pt(64, 40))], close: false), width: Ink.line * 2.2)
        p.line(.curve(pt(36, 40), [(pt(36, 26), pt(64, 26), pt(64, 40))], close: false))
        let box = Path.soft([pt(10, 46), pt(90, 44), pt(87, 90), pt(13, 91)], radius: 4)
        p.shape(box, Ink.tomato)
        p.shade(Path(CGRect(x: 0, y: 72, width: 100, height: 30)), inside: box, Color(hex: 0xC94529))
        p.detail(.line([pt(11, 60), pt(89, 58.5)]))
        p.shape(.soft([pt(42, 54), pt(58, 53.5), pt(58, 64), pt(42, 64.5)], radius: 2), Ink.marigold)
    }
}

extension Path {
    /// A hand-placed outline with softened corners: authored points, never a perfect rectangle.
    static func soft(_ points: [CGPoint], radius: CGFloat) -> Path {
        var path = Path()
        let count = points.count
        func toward(_ from: CGPoint, _ to: CGPoint, _ distance: CGFloat) -> CGPoint {
            let length = max(hypot(to.x - from.x, to.y - from.y), 0.001)
            let k = min(distance / length, 0.5)
            return CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
        }
        for index in 0..<count {
            let previous = points[(index + count - 1) % count], corner = points[index], next = points[(index + 1) % count]
            let start = toward(corner, previous, radius), end = toward(corner, next, radius)
            if index == 0 { path.move(to: start) } else { path.addLine(to: start) }
            path.addQuadCurve(to: end, control: corner)
        }
        path.closeSubpath()
        return path
    }
}
