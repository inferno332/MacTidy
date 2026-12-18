// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// MacTidy's illustration palette and line. See docs/identity.md.
///
/// Seven colours and two neutrals. Pictures block colour flat; the page stays quiet so they carry it.
public enum Ink {
    /// Every outline, pupil and hard shadow: a blue-black, so the line reads warm on cream.
    public static let ink = Color(hex: 0x17182B)
    public static let navy = Color(hex: 0x253063)
    public static let cobalt = Color(hex: 0x3152DA)
    public static let cobaltDeep = Color(hex: 0x223AA6)
    public static let cobaltLight = Color(hex: 0xA9B8FF)
    public static let coral = Color(hex: 0xF2604A)
    public static let coralDeep = Color(hex: 0xC8442F)
    public static let tangerine = Color(hex: 0xF7923A)
    public static let tangerineDeep = Color(hex: 0xD6701E)
    public static let mustard = Color(hex: 0xEDBA36)
    public static let mustardDeep = Color(hex: 0xC6951C)
    public static let mint = Color(hex: 0x95D5B6)
    public static let mintDeep = Color(hex: 0x5FAA87)
    public static let lint = Color(hex: 0xDDD3C2)
    public static let lintDeep = Color(hex: 0xB8AA93)
    /// Paper, labels, eye whites.
    public static let card = Color(hex: 0xFCF3E1)
    public static let cardDeep = Color(hex: 0xEADBBD)
    public static let kraft = Color(hex: 0xD9A56A)
    public static let kraftDeep = Color(hex: 0xB0814A)
    public static let steel = Color(hex: 0xA3A8BE)
    public static let steelDeep = Color(hex: 0x7C829C)
    /// The sticker edge behind art on dark pages.
    public static let cut = Color(hex: 0x454D7E)

    // Older names, kept so every drawing speaks the same palette.
    public static let marigold = mustard
    public static let marigoldDeep = mustardDeep
    public static let tomato = coral

    /// The outline weight, in drawing units (most drawings are about 100 units tall).
    public static let line: CGFloat = 3.2
    /// Inner details: plates, folds, tape edges.
    public static let detail: CGFloat = line * 0.62
    /// Where the hard shadow falls: down and to the right, everywhere.
    public static let shadowOffset = CGSize(width: 3.5, height: 4)
    /// How far a hand-drawn contour strays from its plan, in drawing units.
    public static let wobble: CGFloat = 0.75
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Draws a picture twice: once as its flat hard shadow, then in ink and colour.
/// Every drawing in the library goes through a pen, so outline, shadow and detail weights stay the same,
/// and every contour is redrawn by hand: it strays a little from its plan and the line thickens on the
/// shadow side, as a brush pen does.
struct Pen {
    var context: GraphicsContext
    /// Draws only the silhouette, in `silhouette`, widened by `spread`: for the shadow and the sticker edge.
    let isShadow: Bool
    var silhouette: Color = .black
    var spread: CGFloat = 0
    /// How much contours wobble; 0 draws them exactly as planned (for text tags and tiny marks).
    var hand: CGFloat = Ink.wobble
    /// Line weight against the drawing's own units: a picture drawn scaled down keeps the scene's one line.
    var weight: CGFloat = 1

    /// An outlined, filled shape.
    func shape(_ path: Path, _ fill: Color) {
        let drawn = path.handDrawn(hand)
        if isShadow {
            context.fill(drawn, with: .color(silhouette))
            context.stroke(drawn, with: .color(silhouette), style: Self.round(Ink.line * weight + spread))
        } else {
            context.fill(drawn, with: .color(fill))
            outline(drawn, width: Ink.line * weight)
        }
    }

    /// A shape with no outline of its own, such as a highlight inside another shape.
    func fill(_ path: Path, _ fill: Color) {
        guard !isShadow else { return }
        context.fill(path.handDrawn(hand * 0.6), with: .color(fill))
    }

    /// A free ink line, such as an antenna: it casts a shadow too.
    func line(_ path: Path, width: CGFloat = Ink.line) {
        let drawn = path.handDrawn(hand * 0.7)
        if isShadow {
            context.stroke(drawn, with: .color(silhouette), style: Self.round(width * weight + spread))
        } else {
            outline(drawn, width: width * weight)
        }
    }

    /// An inner ink line. It sits on a surface, so it casts no shadow.
    func detail(_ path: Path, width: CGFloat = Ink.detail) {
        guard !isShadow else { return }
        context.stroke(path.handDrawn(hand * 0.6), with: .color(Ink.ink), style: Self.round(width * weight))
    }

    /// The one hard-edged shade of a shape, kept inside it.
    func shade(_ region: Path, inside shape: Path, _ color: Color) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape.handDrawn(hand))
        inner.fill(region.handDrawn(hand), with: .color(color))
    }

    /// Printed dots inside a shape, growing towards `toward`: a shade that keeps the colour under it.
    /// For a few chosen surfaces only, never as an overall texture.
    func halftone(_ region: Path, inside shape: Path, _ color: Color, toward: CGPoint, spacing: CGFloat = 4.2, size: CGFloat = 1.9) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape.handDrawn(hand))
        inner.clip(to: region)
        let box = region.boundingRect.intersection(shape.boundingRect)
        guard !box.isNull, box.width > 0, box.height > 0 else { return }
        let reach = max(hypot(box.width, box.height), 1)
        var dots = Path()
        var row = 0
        var y = box.minY
        while y <= box.maxY + spacing {
            var x = box.minX + (row.isMultiple(of: 2) ? 0 : spacing / 2)
            while x <= box.maxX + spacing {
                let near = 1 - min(hypot(toward.x - x, toward.y - y) / reach, 1)
                let r = size * pow(near, 1.6) * 1.25
                if r > 0.3 { dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
                x += spacing
            }
            y += spacing * 0.87
            row += 1
        }
        inner.fill(dots, with: .color(color))
    }

    /// Hand-ruled hatching inside a shape: for shade that should read as drawn, not filled.
    func hatch(_ region: Path, inside shape: Path, spacing: CGFloat = 3.6, angle: CGFloat = 52, color: Color = Ink.ink.opacity(0.55)) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape.handDrawn(hand))
        inner.clip(to: region)
        let box = region.boundingRect.intersection(shape.boundingRect)
        guard !box.isNull, box.width > 0 else { return }
        let radians = angle * .pi / 180, dx = cos(radians), dy = sin(radians)
        let length = hypot(box.width, box.height)
        var strokes = Path()
        var offset = -length
        var k = 0
        while offset < length {
            let c = pt(box.midX - dy * offset, box.midY + dx * offset)
            // Each stroke a touch shorter or longer, as a hand rules them.
            let stretch = length * (0.5 + CGFloat((k * 37) % 7) * 0.02)
            strokes.move(to: pt(c.x - dx * stretch, c.y - dy * stretch))
            strokes.addLine(to: pt(c.x + dx * stretch, c.y + dy * stretch))
            offset += spacing
            k += 1
        }
        inner.stroke(strokes, with: .color(color), style: Self.round(Ink.detail * 0.55 * weight))
    }

    /// Details kept inside a shape, such as the plates on Roly's back.
    func inside(_ shape: Path, _ draw: (Pen) -> Void) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape.handDrawn(hand))
        draw(Pen(context: inner, isShadow: false, hand: hand, weight: weight))
    }

    /// The pen moved by `transform`. Give the transform's `scale` to keep the line weight as it was.
    func moved(_ transform: CGAffineTransform, scale: CGFloat = 1) -> Pen {
        var moved = context
        moved.concatenate(transform)
        return Pen(context: moved, isShadow: isShadow, silhouette: silhouette, spread: spread, hand: hand, weight: weight / max(abs(scale), 0.01))
    }

    /// The same pen with exact contours: for type and other things that must not wobble.
    var exact: Pen { Pen(context: context, isShadow: isShadow, silhouette: silhouette, spread: spread, hand: 0, weight: weight) }

    /// A brush-pen outline: the line, and a second, thinner pass nudged towards the shadow,
    /// so the lower-right edges carry more weight than the lit ones.
    private func outline(_ path: Path, width: CGFloat) {
        context.stroke(path, with: .color(Ink.ink), style: Self.round(width))
        context.stroke(path.offsetBy(dx: width * 0.22, dy: width * 0.26), with: .color(Ink.ink), style: Self.round(width * 0.72))
    }

    static func round(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }

    /// Draws `picture` (in units of `canvas`) centred and scaled to fit `size`, with its hard shadow.
    static func render(in context: GraphicsContext, size: CGSize, canvas: CGSize, shadow: Double, cut: Color? = nil, _ picture: (Pen) -> Void) {
        let scale = min(size.width / canvas.width, size.height / canvas.height)
        var placed = context
        placed.translateBy(x: (size.width - canvas.width * scale) / 2, y: (size.height - canvas.height * scale) / 2)
        placed.scaleBy(x: scale, y: scale)
        // On dark pages the picture sits on a die-cut sticker edge, so its free ink lines stay visible.
        if let cut {
            picture(Pen(context: placed, isShadow: true, silhouette: cut, spread: 7))
        }
        // The shadow is drawn solid into a layer, then laid down at one opacity, so overlaps do not darken.
        var shadowLayer = placed
        shadowLayer.opacity = shadow
        shadowLayer.drawLayer { layer in
            layer.translateBy(x: Ink.shadowOffset.width, y: Ink.shadowOffset.height)
            picture(Pen(context: layer, isShadow: true))
        }
        picture(Pen(context: placed, isShadow: false))
    }
}

/// Path building in drawing units, so the pictures read as a list of strokes.
extension Path {
    static func curve(_ start: CGPoint, _ segments: [(CGPoint, CGPoint, CGPoint)], close: Bool = true) -> Path {
        var path = Path()
        path.move(to: start)
        for (c1, c2, end) in segments { path.addCurve(to: end, control1: c1, control2: c2) }
        if close { path.closeSubpath() }
        return path
    }

    static func line(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        return path
    }

    static func oval(_ center: CGPoint, _ width: CGFloat, _ height: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height))
    }

    /// A smooth closed shape through `points`, as a hand traces round them. No corners, no straight runs.
    static func blob(_ points: [CGPoint]) -> Path {
        guard points.count > 2 else { return Path() }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { pt((a.x + b.x) / 2, (a.y + b.y) / 2) }
        var path = Path()
        path.move(to: mid(points[points.count - 1], points[0]))
        for index in points.indices {
            path.addQuadCurve(to: mid(points[index], points[(index + 1) % points.count]), control: points[index])
        }
        path.closeSubpath()
        return path
    }

    func offsetBy(dx: CGFloat, dy: CGFloat) -> Path { applying(CGAffineTransform(translationX: dx, y: dy)) }

    /// The same path as a hand would draw it: walked in short steps, each pushed off the plan by a
    /// slow, seeded wave, then smoothed. The seed comes from the path's own size, so a shape keeps its
    /// wobble while it moves, and two shapes of different size never wobble alike.
    func handDrawn(_ amount: CGFloat) -> Path {
        guard amount > 0, !isEmpty else { return self }
        let box = boundingRect
        guard box.width.isFinite, max(box.width, box.height) > 4 else { return self }
        let seed = Double((Int(box.width / 3) &* 73 &+ Int(box.height / 3) &* 151) % 997)
        var runs: [(points: [CGPoint], closed: Bool)] = []
        var current: [CGPoint] = []
        var start = CGPoint.zero, last = CGPoint.zero
        let step: CGFloat = 3.2

        func add(_ point: CGPoint) {
            if let previous = current.last, hypot(point.x - previous.x, point.y - previous.y) < 0.01 { return }
            current.append(point)
        }
        func sample(_ count: Int, _ at: (CGFloat) -> CGPoint) {
            for k in 1...max(count, 1) { add(at(CGFloat(k) / CGFloat(max(count, 1)))) }
        }
        func steps(_ length: CGFloat) -> Int { max(Int(length / step), 1) }
        func finish(closed: Bool) {
            if current.count > 1 { runs.append((current, closed)) }
            current = []
        }

        forEach { element in
            switch element {
            case .move(let to):
                finish(closed: false)
                start = to; last = to
                add(to)
            case .line(let to):
                let from = last
                sample(steps(hypot(to.x - from.x, to.y - from.y))) { t in pt(from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t) }
                last = to
            case .quadCurve(let to, let c):
                let from = last
                let length = hypot(c.x - from.x, c.y - from.y) + hypot(to.x - c.x, to.y - c.y)
                sample(steps(length)) { t in
                    let u = 1 - t
                    return pt(u * u * from.x + 2 * u * t * c.x + t * t * to.x, u * u * from.y + 2 * u * t * c.y + t * t * to.y)
                }
                last = to
            case .curve(let to, let c1, let c2):
                let from = last
                let length = hypot(c1.x - from.x, c1.y - from.y) + hypot(c2.x - c1.x, c2.y - c1.y) + hypot(to.x - c2.x, to.y - c2.y)
                sample(steps(length)) { t in
                    let u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    return pt(a * from.x + b * c1.x + c * c2.x + d * to.x, a * from.y + b * c1.y + c * c2.y + d * to.y)
                }
                last = to
            case .closeSubpath:
                if hypot(start.x - last.x, start.y - last.y) > 0.01 {
                    let from = last
                    sample(steps(hypot(start.x - from.x, start.y - from.y))) { t in pt(from.x + (start.x - from.x) * t, from.y + (start.y - from.y) * t) }
                }
                if let first = current.first, let end = current.last, hypot(first.x - end.x, first.y - end.y) < 0.01 { current.removeLast() }
                finish(closed: true)
                last = start
            }
        }
        finish(closed: false)

        var drawn = Path()
        for (index, run) in runs.enumerated() {
            let points = run.points, count = points.count
            guard count > 2 else { drawn.addLines(points); continue }
            // Push each point along its normal by a slow wave of the distance walked.
            var walked: CGFloat = 0
            var moved: [CGPoint] = []
            moved.reserveCapacity(count)
            for k in 0..<count {
                if k > 0 { walked += hypot(points[k].x - points[k - 1].x, points[k].y - points[k - 1].y) }
                let before = points[run.closed ? (k - 1 + count) % count : max(k - 1, 0)]
                let after = points[run.closed ? (k + 1) % count : min(k + 1, count - 1)]
                let tx = after.x - before.x, ty = after.y - before.y, length = max(hypot(tx, ty), 0.001)
                let phase = seed + Double(index) * 2.3
                var push = sin(Double(walked) * 0.11 + phase) * 0.6 + sin(Double(walked) * 0.29 + phase * 1.7) * 0.4
                // Open lines start and end where they were planned, as a pen sets down and lifts.
                if !run.closed { push *= Double(min(CGFloat(k), CGFloat(count - 1 - k), 3) / 3) }
                moved.append(pt(points[k].x - ty / length * amount * CGFloat(push), points[k].y + tx / length * amount * CGFloat(push)))
            }
            if run.closed {
                drawn.addPath(.blob(moved))
            } else {
                drawn.move(to: moved[0])
                for k in 1..<(count - 1) {
                    drawn.addQuadCurve(to: pt((moved[k].x + moved[k + 1].x) / 2, (moved[k].y + moved[k + 1].y) / 2), control: moved[k])
                }
                drawn.addLine(to: moved[count - 1])
            }
        }
        return drawn
    }
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
