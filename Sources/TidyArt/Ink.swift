// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// MacTidy's illustration palette and line. See docs/identity.md.
public enum Ink {
    public static let ink = Color(hex: 0x1D1B22)
    public static let cobalt = Color(hex: 0x4C5BD4)
    public static let cobaltDeep = Color(hex: 0x3A47B0)
    public static let cobaltLight = Color(hex: 0xAEB7F7)
    public static let marigold = Color(hex: 0xF6B42C)
    public static let marigoldDeep = Color(hex: 0xD99318)
    public static let tomato = Color(hex: 0xEB5A3C)
    public static let mint = Color(hex: 0x5FC7A2)
    public static let lint = Color(hex: 0xCFC8DA)
    public static let lintDeep = Color(hex: 0xADA4BE)
    public static let card = Color(hex: 0xFFF8EA)
    public static let kraft = Color(hex: 0xD9A76A)
    public static let kraftDeep = Color(hex: 0xB9864C)
    public static let steel = Color(hex: 0x9AA3B5)
    /// The sticker edge behind art on dark pages.
    public static let cut = Color(hex: 0x4A4658)

    /// The one outline weight, in drawing units (most drawings are about 100 units tall).
    public static let line: CGFloat = 3.4
    /// Inner details: plates, folds, tape edges.
    public static let detail: CGFloat = line * 0.75
    /// Where the hard shadow falls: down and to the right, everywhere.
    public static let shadowOffset = CGSize(width: 3, height: 3.5)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Draws a picture twice: once as its flat hard shadow, then in ink and colour.
/// Every drawing in the library goes through a pen, so outline, shadow and detail weights stay the same.
struct Pen {
    var context: GraphicsContext
    /// Draws only the silhouette, in `silhouette`, widened by `spread`: for the shadow and the sticker edge.
    let isShadow: Bool
    var silhouette: Color = .black
    var spread: CGFloat = 0

    /// An outlined, filled shape.
    func shape(_ path: Path, _ fill: Color) {
        if isShadow {
            context.fill(path, with: .color(silhouette))
            context.stroke(path, with: .color(silhouette), style: Self.round(Ink.line + spread))
        } else {
            context.fill(path, with: .color(fill))
            context.stroke(path, with: .color(Ink.ink), style: Self.round(Ink.line))
        }
    }

    /// A shape with no outline of its own, such as a highlight inside another shape.
    func fill(_ path: Path, _ fill: Color) {
        guard !isShadow else { return }
        context.fill(path, with: .color(fill))
    }

    /// A free ink line, such as an antenna: it casts a shadow too.
    func line(_ path: Path, width: CGFloat = Ink.line) {
        context.stroke(path, with: .color(isShadow ? silhouette : Ink.ink), style: Self.round(width + (isShadow ? spread : 0)))
    }

    /// An inner ink line. It sits on a surface, so it casts no shadow.
    func detail(_ path: Path, width: CGFloat = Ink.detail) {
        guard !isShadow else { return }
        context.stroke(path, with: .color(Ink.ink), style: Self.round(width))
    }

    /// The one hard-edged shade of a shape, kept inside it.
    func shade(_ region: Path, inside shape: Path, _ color: Color) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape)
        inner.fill(region, with: .color(color))
    }

    /// Details kept inside a shape, such as the plates on Roly's back.
    func inside(_ shape: Path, _ draw: (Pen) -> Void) {
        guard !isShadow else { return }
        var inner = context
        inner.clip(to: shape)
        draw(Pen(context: inner, isShadow: false))
    }

    func moved(_ transform: CGAffineTransform) -> Pen {
        var moved = context
        moved.concatenate(transform)
        return Pen(context: moved, isShadow: isShadow, silhouette: silhouette, spread: spread)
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
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
