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

/// What a scene is drawn with, besides its pen: the stage width, the readings as they animate,
/// the clock (0 when still), the reaction hop, and whether the page is dark.
struct StageFrame {
    let width: CGFloat
    let r: Readings
    let t: Double
    let hop: CGFloat
    let dark: Bool
    let live: Bool

    /// Colour blocks behind the action: full strength on cream; on a dark page each has its own
    /// night tone, deep but still itself, so mustard never turns olive against the navy.
    func block(_ color: Color) -> Color {
        guard dark else { return color }
        return Self.night[color] ?? color.opacity(0.3)
    }

    private static let night: [Color: Color] = [
        Ink.mustard: Color(hex: 0x7E601A), Ink.mint: Color(hex: 0x2C6752), Ink.cobaltLight: Color(hex: 0x34438F),
        Ink.coral: Color(hex: 0x8A3529), Ink.tangerine: Color(hex: 0x9C4418),
    ]
}

/// Draws a scene on a stage 220 units tall and as wide as the view. The room is painted first,
/// then everything standing in it with its hard shadow. `live` keeps time running for scenes
/// that show real work; otherwise the scene is one still frame. Readings animate between values.
struct StageView: View, @MainActor Animatable {
    var readings: Readings
    let live: Bool
    let hop: CGFloat
    let draw: (Pen, StageFrame) -> Void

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
            let dark = scheme == .dark
            let frame = StageFrame(width: width, r: readings, t: t, hop: hop, dark: dark, live: live)
            var placed = context
            placed.scaleBy(x: scale, y: scale)
            Stage.room(placed, width: width, dark: dark)
            // On a dark page everything stands on a die-cut sticker edge, so its ink line still reads.
            if dark { draw(Pen(context: placed, isShadow: true, silhouette: Ink.cut, spread: 5), frame) }
            var shadow = placed
            shadow.opacity = ArtShadow.opacity(scheme)
            shadow.drawLayer { layer in
                layer.translateBy(x: Ink.shadowOffset.width, y: Ink.shadowOffset.height)
                draw(Pen(context: layer, isShadow: true), frame)
            }
            draw(Pen(context: placed, isShadow: false), frame)
        }
    }
}

/// The shared room every scene stands in, and the props that recur across scenes.
enum Stage {
    static let height: CGFloat = 220
    /// Where things stand.
    static let ground: CGFloat = 188

    static func wall(_ dark: Bool) -> Color { dark ? Color(hex: 0x1C2140) : Color(hex: 0xF4E8D0) }
    static func floor(_ dark: Bool) -> Color { dark ? Color(hex: 0x262D55) : Color(hex: 0xE6CFA6) }

    static func room(_ context: GraphicsContext, width: CGFloat, dark: Bool) {
        context.fill(Path(CGRect(x: 0, y: 0, width: width, height: ground)), with: .color(wall(dark)))
        context.fill(Path(CGRect(x: 0, y: ground, width: width, height: height - ground)), with: .color(floor(dark)))
        let edge = Path.line([pt(-4, ground), pt(width + 4, ground)]).handDrawn(0.5)
        context.stroke(edge, with: .color(Ink.ink), style: Pen.round(Ink.line))
        // Hand ticks under the ground line, hand-spaced: the floor recedes without boards or texture.
        var x: CGFloat = 14
        var step = 0
        let tick = Ink.ink.opacity(dark ? 0.45 : 0.28)
        while x < width {
            let length: CGFloat = [9, 6, 12, 7, 10][step % 5], lean: CGFloat = [-4, -3, -5, -2, -4][step % 5]
            context.stroke(.line([pt(x, ground + 5), pt(x + lean, ground + 5 + length)]), with: .color(tick), style: Pen.round(Ink.detail * 0.8))
            x += [37, 52, 29, 61, 44][step % 5]
            step += 1
        }
    }

    // MARK: Backdrop

    /// A large flat colour block on the wall, no outline: where the composition's weight sits.
    /// Dots, when given, print a halftone that fades away from `toward`.
    static func backdrop(_ p: Pen, _ shape: Path, _ color: Color, dots: Color? = nil, toward: CGPoint? = nil) {
        p.fill(shape, color)
        if let dots, let toward { p.halftone(shape, inside: shape, dots, toward: toward, spacing: 6.5, size: 2.6) }
    }

    /// An ink line that is also a solid tube: a neck, a stalk, a pipe.
    static func tube(_ p: Pen, _ path: Path, width: CGFloat, _ color: Color) {
        let drawn = path.handDrawn(p.hand * 0.6)
        if p.isShadow {
            p.context.stroke(drawn, with: .color(p.silhouette), style: Pen.round(width + Ink.line * 2 + p.spread))
        } else {
            p.context.stroke(drawn, with: .color(Ink.ink), style: Pen.round(width + Ink.line * 2))
            p.context.stroke(drawn, with: .color(color), style: Pen.round(width))
        }
    }

    // MARK: Placing the cast

    static func roly(_ p: Pen, _ pose: RolyPose, t: Double?, x: CGFloat, ground y: CGFloat = ground, scale: CGFloat = 1, facingLeft: Bool = false, hop: CGFloat = 0) {
        Roly.draw(pose, t: t, hop: hop, in: placed(p, x: x, y: y, scale: scale, facingLeft: facingLeft))
    }

    static func roly(_ p: Pen, rig: Roly.Rig, x: CGFloat, ground y: CGFloat = ground, scale: CGFloat = 1, facingLeft: Bool = false) {
        Roly.draw(rig, in: placed(p, x: x, y: y, scale: scale, facingLeft: facingLeft))
    }

    private static func placed(_ p: Pen, x: CGFloat, y: CGFloat, scale: CGFloat, facingLeft: Bool) -> Pen {
        p.moved(CGAffineTransform(translationX: x, y: y).scaledBy(x: facingLeft ? -scale : scale, y: scale).translatedBy(x: -64, y: -100), scale: scale)
    }

    /// A member of the cast, drawn from its feet at `x` on `y`.
    static func at(_ p: Pen, x: CGFloat, ground y: CGFloat = ground, scale: CGFloat = 1, facingLeft: Bool = false, _ draw: (Pen) -> Void) {
        draw(p.moved(CGAffineTransform(translationX: x, y: y).scaledBy(x: facingLeft ? -scale : scale, y: scale), scale: scale))
    }

    static func object(_ p: Pen, _ object: ArtObject, x: CGFloat, size: CGFloat, ground y: CGFloat = ground, t: Double = 0.3) {
        let moved = p.moved(CGAffineTransform(translationX: x, y: y).scaledBy(x: size / 100, y: size / 100).translatedBy(x: -50, y: -92), scale: size / 100)
        Objects.draw(object, t: t, in: moved)
    }

    /// A clutter creature standing on `y`.
    static func clutter(_ p: Pen, _ kind: Cast.Clutter, x: CGFloat, ground y: CGFloat = ground, size: CGFloat, look: CGFloat = 0.6, seed: Int = 0, hop: CGFloat = 0, scared: Bool = false) {
        Cast.clutter(p.moved(CGAffineTransform(translationX: x, y: y - hop)), kind, size: size, look: look, seed: seed, scared: scared)
    }

    /// A hand-made lump: never a circle, and the same lump each time for the same seed.
    static func lump(_ c: CGPoint, _ r: CGFloat, seed: Int) -> Path {
        let shapes: [[CGFloat]] = [[1.0, 0.9, 1.06, 0.94, 1.02, 0.88, 1.05, 0.95], [0.95, 1.05, 0.9, 1.04, 0.93, 1.06, 0.92, 1.0], [1.04, 0.92, 1.0, 0.9, 1.07, 0.95, 0.9, 1.03]]
        let lumps = shapes[abs(seed) % shapes.count]
        let points = lumps.enumerated().map { index, scale -> CGPoint in
            let angle = CGFloat(index) / CGFloat(lumps.count) * 2 * .pi + CGFloat(seed % 5) * 0.3
            return pt(c.x + cos(angle) * r * scale, c.y + sin(angle) * r * scale * 0.92)
        }
        return .blob(points)
    }

    // MARK: Props

    /// A name cut to fit a label; the full name is always in the list beside the scene.
    static func short(_ title: String, _ limit: Int) -> String {
        title.count > limit ? String(title.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…" : title
    }

    /// A card tag hung from a pin: where real names and numbers sit inside a scene.
    static func label(_ p: Pen, _ title: String, _ detail: String? = nil, at center: CGPoint, tilt: CGFloat = 0, accent: Color = Ink.card) {
        let titleText = p.context.resolve(Text(verbatim: title).font(.system(size: 10.5, weight: .heavy, design: .rounded)).foregroundStyle(Ink.ink))
        let detailText = detail.map { p.context.resolve(Text(verbatim: $0).font(.system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(Ink.ink.opacity(0.78))) }
        let width = max(titleText.measure(in: CGSize(width: 200, height: 40)).width, detailText?.measure(in: CGSize(width: 200, height: 40)).width ?? 0) + 16
        let height: CGFloat = detail == nil ? 18 : 30
        let tag = p.moved(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: tilt * .pi / 180))
        // A notched tag: one corner clipped, as a luggage tag is.
        let w = width / 2, h = height / 2
        let box = Path.line([pt(-w + 6, -h), pt(w, -h - 0.8), pt(w + 0.6, h), pt(-w - 0.4, h + 0.5), pt(-w, -h + 6)])
        tag.shape(box.closed, accent)
        guard !p.isShadow else { return }
        tag.context.fill(.oval(pt(-w + 5, -h + 5), 3, 3), with: .color(Ink.ink))
        if let detailText {
            tag.context.draw(titleText, at: pt(1.5, -6.5))
            tag.context.draw(detailText, at: pt(1.5, 6.5))
        } else {
            tag.context.draw(titleText, at: pt(1.5, 0))
        }
    }

    /// A wall shelf with odd jars: the background of a working room.
    static func shelf(_ p: Pen, x: CGFloat, y: CGFloat, width: CGFloat) {
        p.shape(.soft([pt(x, y), pt(x + width, y - 1), pt(x + width + 2, y + 7), pt(x - 1, y + 8)], radius: 2), Ink.kraft)
        p.line(.line([pt(x + 12, y + 8), pt(x + 18, y + 22)]), width: Ink.detail)
        p.line(.line([pt(x + width - 12, y + 8), pt(x + width - 18, y + 22)]), width: Ink.detail)
        guard width > 60 else { return }
        // A squat jar, a tall bottle, a tin leaning on it: never three of a kind.
        let jx = x + width * 0.2
        let jar = Path.blob([pt(jx - 9, y), pt(jx - 10, y - 12), pt(jx - 7, y - 18), pt(jx + 7, y - 18), pt(jx + 10, y - 12), pt(jx + 9, y)])
        p.shape(jar, Ink.card)
        p.shade(Path(CGRect(x: jx - 12, y: y - 9, width: 24, height: 12)), inside: jar, Ink.mint)
        p.shape(.soft([pt(jx - 8, y - 22), pt(jx + 8, y - 22.5), pt(jx + 8, y - 17), pt(jx - 8, y - 17)], radius: 1.5), Ink.coral)
        let bx = x + width * 0.5
        let bottle = Path.blob([pt(bx - 7, y), pt(bx - 8, y - 18), pt(bx - 3, y - 24), pt(bx - 3, y - 32), pt(bx + 3, y - 32), pt(bx + 3, y - 24), pt(bx + 8, y - 18), pt(bx + 7, y)])
        p.shape(bottle, Ink.cobaltLight)
        p.detail(.line([pt(bx - 4, y - 14), pt(bx - 4, y - 6)]))
        let tx = x + width * 0.74
        let tin = p.moved(CGAffineTransform(translationX: tx, y: y).rotated(by: -0.18))
        tin.shape(.soft([pt(-8, -16), pt(8, -16), pt(8, 0), pt(-8, 0)], radius: 2), Ink.mustard)
        tin.detail(.line([pt(-8, -11), pt(8, -11)]))
    }

    /// A pegboard with a few tools hung on it.
    static func pegboard(_ p: Pen, x: CGFloat, y: CGFloat) {
        let board = Path.soft([pt(x, y), pt(x + 92, y + 1), pt(x + 91, y + 66), pt(x + 1, y + 64)], radius: 4)
        p.shape(board, Ink.kraft)
        p.inside(board) { inner in
            for row in 0..<4 { for column in 0..<7 { inner.context.fill(.oval(pt(x + 10 + CGFloat(column) * 12.5, y + 10 + CGFloat(row) * 15), 2.4, 2.4), with: .color(Ink.kraftDeep)) } }
        }
        p.shape(.soft([pt(x + 16, y + 8), pt(x + 20, y + 8), pt(x + 21, y + 34), pt(x + 15, y + 34)], radius: 1.5), Ink.kraftDeep)
        p.shape(.blob([pt(x + 9, y + 34), pt(x + 27, y + 33), pt(x + 28, y + 46), pt(x + 18, y + 49), pt(x + 8, y + 46)]), Ink.mustard)
        p.shape(.soft([pt(x + 40, y + 16), pt(x + 62, y + 16), pt(x + 60, y + 40), pt(x + 42, y + 40)], radius: 3), Ink.steel)
        p.shape(.soft([pt(x + 72, y + 12), pt(x + 77, y + 12), pt(x + 77, y + 40), pt(x + 72, y + 40)], radius: 1.5), Ink.coral)
        p.shape(.soft([pt(x + 68, y + 40), pt(x + 81, y + 40), pt(x + 82, y + 47), pt(x + 67, y + 47)], radius: 1.5), Ink.steel)
    }

    /// A potted plant with too many leaves for its pot: the one living thing in every room.
    static func plant(_ p: Pen, x: CGFloat, ground y: CGFloat = ground, size s: CGFloat = 1, droop: CGFloat = 0) {
        let leaves: [(CGFloat, CGFloat, Color)] = [(-0.9, 34, Ink.mintDeep), (-0.35, 44, Ink.mint), (0.15, 40, Ink.mintDeep), (0.7, 32, Ink.mint), (1.1, 22, Ink.mintDeep)]
        for (a, length, color) in leaves {
            let angle = a + droop * (a > 0 ? 0.5 : -0.5), l = length * s * (1 - droop * 0.2)
            let base = pt(x, y - 30 * s)
            let tip = pt(base.x + sin(angle) * l, base.y - cos(angle) * l)
            let side = pt(-cos(angle) * 7 * s, -sin(angle) * 7 * s)
            p.shape(.curve(base, [(pt(base.x + side.x + (tip.x - base.x) * 0.3, base.y + side.y + (tip.y - base.y) * 0.3), pt(tip.x + side.x * 0.5, tip.y + side.y * 0.5), tip),
                                  (pt(tip.x - side.x * 0.4, tip.y - side.y * 0.4), pt(base.x - side.x * 0.6 + (tip.x - base.x) * 0.4, base.y - side.y * 0.6 + (tip.y - base.y) * 0.4), base)]), color)
            p.detail(.line([base, pt(base.x + (tip.x - base.x) * 0.75, base.y + (tip.y - base.y) * 0.75)]), width: Ink.detail * 0.7)
        }
        let pot = Path.blob([pt(x - 16, y - 32), pt(x, y - 33), pt(x + 16, y - 32), pt(x + 12, y - 1), pt(x, y), pt(x - 12, y - 1)])
        p.shape(pot, Ink.coral)
        p.hatch(Path(CGRect(x: x + 2, y: y - 34, width: 20, height: 36)), inside: pot, spacing: 3)
        p.detail(.line([pt(x - 15, y - 25), pt(x + 15, y - 25.5)]))
    }

    /// The bin everything goes into. `fill` 0...1 is how much has gone in; the lid lifts as it fills.
    static func bin(_ p: Pen, x: CGFloat, fill: CGFloat, size: CGFloat = 1) {
        let s = size, top = ground - 78 * s
        let body = Path.curve(pt(x - 30 * s, top), [
            (pt(x - 10 * s, top - 2 * s), pt(x + 12 * s, top - 2 * s), pt(x + 31 * s, top)),
            (pt(x + 29 * s, top + 30 * s), pt(x + 27 * s, top + 60 * s), pt(x + 24 * s, ground)),
            (pt(x + 8 * s, ground + 1.5 * s), pt(x - 8 * s, ground + 1.5 * s), pt(x - 26 * s, ground)),
            (pt(x - 28 * s, top + 60 * s), pt(x - 29 * s, top + 30 * s), pt(x - 30 * s, top)),
        ])
        if fill > 0.02 {
            // What went in shows above the rim: a heap, with a scrap and a crumb on top.
            let heap = min(fill, 1) * 22 * s
            p.shape(lump(pt(x, top + 4 * s - heap * 0.5), 26 * s * (0.6 + min(fill, 1) * 0.4), seed: 2), Ink.lint)
            if fill > 0.6 { clutter(p, .scrap, x: x - 10 * s, ground: top - heap * 0.6, size: 9 * s, look: 0.8, seed: 3, scared: true) }
        }
        p.shape(body, Ink.coral)
        p.halftone(Path(CGRect(x: x + 4 * s, y: top, width: 34 * s, height: 90 * s)), inside: body, Ink.coralDeep, toward: pt(x + 30 * s, ground), spacing: 3.8, size: 1.9)
        for dx in [-13.0, 1, 13] { p.detail(.line([pt(x + dx * s, top + 14 * s), pt(x + dx * s * 0.86, ground - 10 * s)])) }
        let lift = min(fill, 1) * 14 * s
        let lid = p.moved(CGAffineTransform(translationX: x - 30 * s, y: top).rotated(by: -min(fill, 1) * 0.5).translatedBy(x: -(x - 30 * s), y: -top))
        lid.shape(.soft([pt(x - 34 * s, top - 2 * s - lift * 0.2), pt(x + 34 * s, top - 3 * s - lift * 0.2), pt(x + 33 * s, top + 5 * s), pt(x - 33 * s, top + 5 * s)], radius: 3), Ink.coralDeep)
        lid.shape(.soft([pt(x - 7 * s, top - 9 * s), pt(x + 7 * s, top - 9 * s), pt(x + 7 * s, top - 2 * s), pt(x - 7 * s, top - 2 * s)], radius: 2), Ink.ink)
    }

    /// A crate whose size says how much is in it.
    @discardableResult
    static func crate(_ p: Pen, x: CGFloat, width w: CGFloat, height h: CGFloat, ground y: CGFloat = ground, color: Color = Ink.kraft, deep: Color = Ink.kraftDeep, selected: Bool = false) -> Path {
        let box = Path.soft([pt(x - w / 2, y - h), pt(x + w / 2, y - h - 1), pt(x + w / 2 + 1, y), pt(x - w / 2 - 1, y)], radius: 3)
        p.shape(box, selected ? Ink.mustard : color)
        p.hatch(Path(CGRect(x: x + w * 0.22, y: y - h, width: w, height: h + 2)), inside: box, spacing: 3.4)
        p.inside(box) { inner in
            if h > 26 { inner.detail(.line([pt(x - w / 2, y - h * 0.5), pt(x + w / 2, y - h * 0.5 - 0.6)])) }
            inner.detail(.line([pt(x - w / 2 + 5, y - h + 3), pt(x + w / 2 - 6, y - 4)]), width: Ink.detail * 0.8)
        }
        if h > 50 && w > 40 {
            // A cobalt stamp on a big crate: this side up.
            let c = pt(x - w * 0.18, y - h * 0.72)
            if !p.isShadow {
                p.context.stroke(Path.oval(c, 17, 16).handDrawn(0.5), with: .color(Ink.cobalt.opacity(0.85)), style: Pen.round(1.6))
                p.context.stroke(Path.line([pt(c.x, c.y + 5), pt(c.x, c.y - 5)]), with: .color(Ink.cobalt.opacity(0.85)), style: Pen.round(1.6))
                p.context.stroke(Path.line([pt(c.x - 3.5, c.y - 1.5), pt(c.x, c.y - 5), pt(c.x + 3.5, c.y - 1.5)]), with: .color(Ink.cobalt.opacity(0.85)), style: Pen.round(1.6))
            }
        }
        return box
    }

    /// A suitcase: an app packed to leave. Its size says how big the app is; stickers make each its own.
    static func suitcase(_ p: Pen, x: CGFloat, width w: CGFloat, height h: CGFloat, ground y: CGFloat = ground, color: Color, seed: Int, lean: CGFloat = 0) {
        let s = p.moved(CGAffineTransform(translationX: x, y: y).rotated(by: lean * .pi / 180))
        // The handle, then the case.
        s.line(.curve(pt(-w * 0.18, -h), [(pt(-w * 0.18, -h - 9), pt(w * 0.18, -h - 9), pt(w * 0.18, -h))], close: false), width: Ink.line * 1.3)
        let body = Path.soft([pt(-w / 2, -h), pt(w / 2, -h - 1), pt(w / 2 + 1, -3), pt(-w / 2 - 1, -3)], radius: min(7, w * 0.15))
        s.shape(body, color)
        s.hatch(Path(CGRect(x: w * 0.18, y: -h - 2, width: w, height: h)), inside: body, spacing: 3.2)
        s.inside(body) { inner in
            inner.detail(.line([pt(-w / 2 + 6, -h), pt(-w / 2 + 6, -3)]))
            inner.detail(.line([pt(w / 2 - 8, -h), pt(w / 2 - 8, -3)]))
        }
        // Wheels.
        for dx in [-w * 0.32, w * 0.32] { s.shape(.oval(pt(dx, -1), 6, 6), Ink.ink) }
        // A sticker or two, different on each case.
        guard w > 34 else { return }
        let stickers: [(CGFloat, CGFloat, Color)] = [(-0.12, 0.42, Ink.mustard), (0.12, 0.68, Ink.mint), (-0.04, 0.3, Ink.coral)]
        let (fx, fy, tone) = stickers[abs(seed) % stickers.count]
        let c = pt(w * fx, -h * fy)
        if seed % 2 == 0 {
            s.shape(.oval(c, 12, 11), tone)
            s.exact.shape(Roly.sparkle(c, 4), Ink.card)
        } else {
            s.shape(.soft([pt(c.x - 8, c.y - 5), pt(c.x + 8, c.y - 6), pt(c.x + 8, c.y + 5), pt(c.x - 8, c.y + 6)], radius: 1.5), tone)
            s.detail(.line([pt(c.x - 4, c.y), pt(c.x + 4, c.y - 0.5)]), width: Ink.detail * 0.8)
        }
    }

    /// The hanging lamp over a scene: its colour is the scene's state.
    static func lamp(_ p: Pen, x: CGFloat, color: Color, swing: CGFloat = 0, drop: CGFloat = 30) {
        let hang = p.moved(CGAffineTransform(translationX: x, y: 0).rotated(by: swing * .pi / 180).translatedBy(x: -x, y: 0))
        hang.line(.line([pt(x, -2), pt(x, drop)]), width: Ink.detail)
        hang.shape(.curve(pt(x - 17, drop + 16), [(pt(x - 15, drop + 4), pt(x - 7, drop - 1), pt(x, drop - 1)), (pt(x + 7, drop - 1), pt(x + 15, drop + 4), pt(x + 18, drop + 16))]), Ink.navy)
        hang.shape(.oval(pt(x + 0.5, drop + 17), 10, 7), color)
    }
}

extension Path {
    /// The same outline, closed.
    var closed: Path {
        var path = self
        path.closeSubpath()
        return path
    }
}
