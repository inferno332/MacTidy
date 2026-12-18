// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A list of numbers SwiftUI can animate between, so a scene's containers, levels and
/// needles move smoothly to each new real reading instead of jumping.
public struct Readings: VectorArithmetic, Sendable {
    public var values: [Double]
    public init(_ values: [Double]) { self.values = values }

    public static var zero: Readings { Readings([]) }
    public static func + (a: Readings, b: Readings) -> Readings { zip(a, b) { $0 + $1 } }
    public static func - (a: Readings, b: Readings) -> Readings { zip(a, b) { $0 - $1 } }
    public mutating func scale(by rhs: Double) { values = values.map { $0 * rhs } }
    public var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
    public subscript(_ index: Int) -> Double { index < values.count ? values[index] : 0 }

    private static func zip(_ a: Readings, _ b: Readings, _ op: (Double, Double) -> Double) -> Readings {
        Readings((0..<max(a.values.count, b.values.count)).map { op(a[$0], b[$0]) })
    }
}

/// Draws a scene on a stage 220 units tall and as wide as the view. The room is painted first,
/// then everything standing in it with its hard shadow. `live` keeps time running for scenes
/// that show real work; otherwise the scene is one still frame. Readings animate between values.
struct StageView: View, @MainActor Animatable {
    var readings: Readings
    let live: Bool
    let draw: (Pen, CGFloat, Readings, Double) -> Void

    var animatableData: Readings {
        get { readings }
        set { readings = newValue }
    }

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if live {
            TimelineView(.animation(minimumInterval: 1 / 20)) { context in
                canvas(t: context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
            }
        } else {
            canvas(t: 0)
        }
    }

    private func canvas(t: Double) -> some View {
        Canvas { context, size in
            let scale = size.height / Stage.height, width = size.width / scale
            var placed = context
            placed.scaleBy(x: scale, y: scale)
            Stage.room(placed, width: width, dark: scheme == .dark)
            var shadow = placed
            shadow.opacity = ArtShadow.opacity(scheme)
            shadow.drawLayer { layer in
                layer.translateBy(x: Ink.shadowOffset.width, y: Ink.shadowOffset.height)
                draw(Pen(context: layer, isShadow: true), width, readings, t)
            }
            draw(Pen(context: placed, isShadow: false), width, readings, t)
        }
    }
}

/// The shared room every scene stands in, and the cast and props that recur across scenes.
enum Stage {
    static let height: CGFloat = 220
    /// Where things stand.
    static let ground: CGFloat = 188

    static func wall(_ dark: Bool) -> Color { dark ? Color(hex: 0x2A2834) : Color(hex: 0xF0E6D2) }
    static func floor(_ dark: Bool) -> Color { dark ? Color(hex: 0x34303F) : Color(hex: 0xE3CFAC) }

    static func room(_ context: GraphicsContext, width: CGFloat, dark: Bool) {
        context.fill(Path(CGRect(x: 0, y: 0, width: width, height: ground)), with: .color(wall(dark)))
        context.fill(Path(CGRect(x: 0, y: ground, width: width, height: height - ground)), with: .color(floor(dark)))
        context.stroke(.line([pt(0, ground), pt(width, ground)]), with: .color(Ink.ink), style: Pen.round(Ink.line))
        // Floorboards, hand-spaced, so the floor has depth without texture.
        var x: CGFloat = 23
        var step = 0
        while x < width {
            let lean: CGFloat = [6, -4, 3, -7, 5][step % 5]
            context.stroke(.line([pt(x, ground + 4), pt(x + lean, height)]), with: .color(Ink.ink.opacity(dark ? 0.35 : 0.16)), style: Pen.round(Ink.detail))
            x += [74, 91, 66, 103, 82][step % 5]
            step += 1
        }
    }

    // MARK: Placing the cast

    static func roly(_ p: Pen, _ pose: RolyPose, t: Double?, x: CGFloat, scale: CGFloat = 1, facingLeft: Bool = false, hop: CGFloat = 0) {
        let moved = p.moved(CGAffineTransform(translationX: x, y: ground).scaledBy(x: facingLeft ? -scale : scale, y: scale).translatedBy(x: -64, y: -100))
        Roly.draw(pose, t: t, hop: hop, in: moved)
    }

    static func object(_ p: Pen, _ object: ArtObject, x: CGFloat, size: CGFloat, ground y: CGFloat = ground, t: Double = 0.3) {
        let moved = p.moved(CGAffineTransform(translationX: x, y: y).scaledBy(x: size / 100, y: size / 100).translatedBy(x: -50, y: -92))
        Objects.draw(object, t: t, in: moved)
    }

    // MARK: Dustlings

    /// A Dustling: a lump of lint with eyes and two thin legs. They are the clutter a scan finds,
    /// and they are harmless, a little smug, and easily caught.
    static func dustling(_ p: Pen, x: CGFloat, ground y: CGFloat = ground, size r: CGFloat, look: CGFloat = 0.6, seed: Int = 0, hop: CGFloat = 0, scared: Bool = false) {
        let center = pt(x, y - r - 5 - hop)
        p.line(.line([pt(x - r * 0.3, center.y + r * 0.8), pt(x - r * 0.38, y - hop)]), width: Ink.detail)
        p.line(.line([pt(x + r * 0.3, center.y + r * 0.8), pt(x + r * 0.4, y - hop)]), width: Ink.detail)
        let body = lump(center, r, seed: seed)
        p.shape(body, Ink.lint)
        p.shade(.oval(pt(center.x + r * 0.45, center.y + r * 0.75), r * 2, r * 1.1), inside: body, Ink.lintDeep)
        // A tuft on top.
        p.detail(.curve(pt(center.x - r * 0.1, center.y - r * 0.9), [(pt(center.x - r * 0.2, center.y - r * 1.4), pt(center.x + r * 0.3, center.y - r * 1.5), pt(center.x + r * 0.15, center.y - r * 1.15))], close: false))
        let eyeY = center.y - r * 0.12, gap = r * 0.36, eye = max(r * 0.42, 3.2)
        for dx in [-gap, gap] {
            p.shape(.oval(pt(center.x + dx + look * r * 0.12, eyeY), eye, eye * (scared ? 1.25 : 1.1)), Ink.card)
            p.fill(.oval(pt(center.x + dx + look * r * 0.22, eyeY + (scared ? -eye * 0.15 : 0)), eye * 0.5, eye * 0.55), Ink.ink)
        }
        if scared { p.detail(.oval(pt(center.x + look * r * 0.15, center.y + r * 0.45), r * 0.22, r * 0.28), width: Ink.detail * 0.8) }
    }

    /// A hand-made lump: never a circle, and the same lump each time for the same seed.
    static func lump(_ c: CGPoint, _ r: CGFloat, seed: Int) -> Path {
        let shapes: [[CGFloat]] = [[1.0, 0.9, 1.06, 0.94, 1.02, 0.88, 1.05, 0.95], [0.95, 1.05, 0.9, 1.04, 0.93, 1.06, 0.92, 1.0], [1.04, 0.92, 1.0, 0.9, 1.07, 0.95, 0.9, 1.03]]
        let lumps = shapes[abs(seed) % shapes.count]
        let points = lumps.enumerated().map { index, scale -> CGPoint in
            let angle = CGFloat(index) / CGFloat(lumps.count) * 2 * .pi + CGFloat(seed % 5) * 0.3
            return pt(c.x + cos(angle) * r * scale, c.y + sin(angle) * r * scale * 0.92)
        }
        var path = Path()
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { pt((a.x + b.x) / 2, (a.y + b.y) / 2) }
        path.move(to: mid(points[points.count - 1], points[0]))
        for index in points.indices {
            let point = points[index], next = points[(index + 1) % points.count]
            path.addQuadCurve(to: mid(point, next), control: pt(point.x + (point.x - c.x) * 0.15, point.y + (point.y - c.y) * 0.15))
        }
        path.closeSubpath()
        return path
    }

    // MARK: Props

    /// A name cut to fit a label; the full name is always in the list beside the scene.
    static func short(_ title: String, _ limit: Int) -> String {
        title.count > limit ? String(title.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…" : title
    }

    /// A card label on a string or a nail: where real names and numbers sit inside a scene.
    static func label(_ p: Pen, _ title: String, _ detail: String? = nil, at center: CGPoint, tilt: CGFloat = 0, accent: Color = Ink.card) {
        let titleText = p.context.resolve(Text(verbatim: title).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Ink.ink))
        let detailText = detail.map { p.context.resolve(Text(verbatim: $0).font(.system(size: 9.5, weight: .medium).monospacedDigit()).foregroundStyle(Ink.ink.opacity(0.75))) }
        let width = max(titleText.measure(in: CGSize(width: 200, height: 40)).width, detailText?.measure(in: CGSize(width: 200, height: 40)).width ?? 0) + 14
        let height: CGFloat = detail == nil ? 18 : 30
        let tag = p.moved(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: tilt * .pi / 180))
        let box = Path.soft([pt(-width / 2, -height / 2), pt(width / 2, -height / 2 - 0.8), pt(width / 2 + 0.6, height / 2), pt(-width / 2 - 0.4, height / 2 + 0.5)], radius: 3.5)
        tag.shape(box, accent)
        guard !p.isShadow else { return }
        if let detailText {
            tag.context.draw(titleText, at: pt(0, -6.5))
            tag.context.draw(detailText, at: pt(0, 6.5))
        } else {
            tag.context.draw(titleText, at: .zero)
        }
    }

    /// A wall shelf with jars, a pegboard with tools: the background of a working room.
    static func shelf(_ p: Pen, x: CGFloat, y: CGFloat, width: CGFloat) {
        p.shape(.soft([pt(x, y), pt(x + width, y - 1), pt(x + width + 2, y + 7), pt(x - 1, y + 8)], radius: 2), Ink.kraft)
        p.line(.line([pt(x + 12, y + 8), pt(x + 18, y + 22)]), width: Ink.detail)
        p.line(.line([pt(x + width - 12, y + 8), pt(x + width - 18, y + 22)]), width: Ink.detail)
        let jars: [(CGFloat, CGFloat, Color)] = [(0.18, 22, Ink.mint), (0.42, 16, Ink.marigold), (0.68, 26, Ink.cobaltLight)]
        for (f, h, color) in jars where width > 60 {
            let jx = x + width * f
            let jar = Path.soft([pt(jx - 8, y - h), pt(jx + 8, y - h - 0.5), pt(jx + 9, y), pt(jx - 9, y)], radius: 3)
            p.shape(jar, Ink.card)
            p.shade(Path(CGRect(x: jx - 10, y: y - h * 0.55, width: 20, height: h)), inside: jar, color)
            p.shape(.soft([pt(jx - 9, y - h - 5), pt(jx + 9, y - h - 5.5), pt(jx + 9, y - h + 1), pt(jx - 9, y - h + 1)], radius: 1.5), Ink.kraftDeep)
        }
    }

    static func pegboard(_ p: Pen, x: CGFloat, y: CGFloat) {
        let board = Path.soft([pt(x, y), pt(x + 92, y + 1), pt(x + 91, y + 66), pt(x + 1, y + 64)], radius: 4)
        p.shape(board, Ink.kraft)
        p.inside(board) { inner in
            for row in 0..<4 { for column in 0..<7 { inner.fill(.oval(pt(x + 10 + CGFloat(column) * 12.5, y + 10 + CGFloat(row) * 15), 2.4, 2.4), Ink.kraftDeep) } }
        }
        // A brush, a dustpan, a scraper.
        p.shape(.soft([pt(x + 16, y + 8), pt(x + 20, y + 8), pt(x + 21, y + 34), pt(x + 15, y + 34)], radius: 1.5), Ink.kraftDeep)
        p.shape(.soft([pt(x + 10, y + 34), pt(x + 26, y + 34), pt(x + 27, y + 46), pt(x + 9, y + 46)], radius: 2), Ink.marigold)
        p.shape(.soft([pt(x + 40, y + 16), pt(x + 62, y + 16), pt(x + 60, y + 40), pt(x + 42, y + 40)], radius: 3), Ink.steel)
        p.shape(.soft([pt(x + 49, y + 6), pt(x + 53, y + 6), pt(x + 53, y + 17), pt(x + 49, y + 17)], radius: 1), Ink.ink)
        p.shape(.soft([pt(x + 72, y + 12), pt(x + 77, y + 12), pt(x + 77, y + 40), pt(x + 72, y + 40)], radius: 1.5), Ink.tomato)
        p.shape(.soft([pt(x + 68, y + 40), pt(x + 81, y + 40), pt(x + 82, y + 47), pt(x + 67, y + 47)], radius: 1.5), Ink.steel)
    }

    /// The bin everything goes into. `fill` 0...1 is how much has gone in; the lid lifts as it fills.
    static func bin(_ p: Pen, x: CGFloat, fill: CGFloat, size: CGFloat = 1) {
        let s = size, top = ground - 78 * s
        let body = Path.curve(pt(x - 30 * s, top), [
            (pt(x - 10 * s, top - 2 * s), pt(x + 12 * s, top - 2 * s), pt(x + 31 * s, top)),
            (pt(x + 29 * s, top + 30 * s), pt(x + 27 * s, top + 60 * s), pt(x + 25 * s, ground)),
            (pt(x + 8 * s, ground + 1.5 * s), pt(x - 8 * s, ground + 1.5 * s), pt(x - 25 * s, ground)),
            (pt(x - 27 * s, top + 60 * s), pt(x - 29 * s, top + 30 * s), pt(x - 30 * s, top)),
        ])
        if fill > 0.02 {
            // What went in shows above the rim as a heap of lint.
            let heap = min(fill, 1) * 22 * s
            p.shape(lump(pt(x, top + 4 * s), 26 * s * (0.6 + min(fill, 1) * 0.4), seed: 2).applying(CGAffineTransform(translationX: 0, y: -heap * 0.5)), Ink.lint)
        }
        p.shape(body, Ink.tomato)
        p.shade(Path(CGRect(x: x + 8 * s, y: top, width: 30 * s, height: 90 * s)), inside: body, Color(hex: 0xC94529))
        for dx in [-12.0, 0, 12] { p.detail(.line([pt(x + dx * s, top + 14 * s), pt(x + dx * s * 0.9, ground - 10 * s)])) }
        let lift = min(fill, 1) * 14 * s
        let lid = p.moved(CGAffineTransform(translationX: x - 30 * s, y: top).rotated(by: -min(fill, 1) * 0.5).translatedBy(x: -(x - 30 * s), y: -top))
        lid.shape(.soft([pt(x - 34 * s, top - 2 * s - lift * 0.2), pt(x + 34 * s, top - 3 * s - lift * 0.2), pt(x + 33 * s, top + 5 * s), pt(x - 33 * s, top + 5 * s)], radius: 3), Color(hex: 0xC94529))
        lid.shape(.soft([pt(x - 7 * s, top - 9 * s), pt(x + 7 * s, top - 9 * s), pt(x + 7 * s, top - 2 * s), pt(x - 7 * s, top - 2 * s)], radius: 2), Ink.ink)
    }

    /// A crate whose size says how much is in it.
    static func crate(_ p: Pen, x: CGFloat, width w: CGFloat, height h: CGFloat, ground y: CGFloat = ground, color: Color = Ink.kraft, deep: Color = Ink.kraftDeep, selected: Bool = false) -> Path {
        let box = Path.soft([pt(x - w / 2, y - h), pt(x + w / 2, y - h - 1), pt(x + w / 2 + 1, y), pt(x - w / 2 - 1, y)], radius: 3)
        p.shape(box, selected ? Ink.marigold : color)
        p.shade(Path(CGRect(x: x + w * 0.22, y: y - h, width: w, height: h + 2)), inside: box, selected ? Ink.marigoldDeep : deep)
        p.inside(box) { inner in
            if h > 26 { inner.detail(.line([pt(x - w / 2, y - h * 0.5), pt(x + w / 2, y - h * 0.5 - 0.6)])) }
            inner.detail(.line([pt(x - w / 2 + 5, y - h + 3), pt(x + w / 2 - 6, y - 4)]), width: Ink.detail * 0.8)
        }
        return box
    }

    /// The hanging lamp over a scene: its colour is the scene's state.
    static func lamp(_ p: Pen, x: CGFloat, color: Color, swing: CGFloat = 0) {
        let hang = p.moved(CGAffineTransform(translationX: x, y: 0).rotated(by: swing * .pi / 180).translatedBy(x: -x, y: 0))
        hang.line(.line([pt(x, -2), pt(x, 30)]), width: Ink.detail)
        hang.shape(.curve(pt(x - 16, 46), [(pt(x - 14, 34), pt(x - 7, 29), pt(x, 29)), (pt(x + 7, 29), pt(x + 14, 34), pt(x + 16, 46))]), Ink.cobaltDeep)
        hang.shape(.oval(pt(x, 47), 10, 7), color)
    }
}
