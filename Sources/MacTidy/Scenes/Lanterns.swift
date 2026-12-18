// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Items that start with the Mac as paper lanterns on a string at dawn: lit
/// when the item is on, dark when off, torn when its program is gone.
struct Lanterns: View {
    let items: [StartupItem]

    var body: some View {
        let shown = Array(items.prefix(14))
        SceneBand(page: .startup, height: 150) { size in
            let slots = SceneSlots.row(weights: shown.map { _ in 1 }, width: size.width, height: size.height,
                                       margin: 30, smallest: 10, largest: 20, baseline: 0.5)
            return zip(shown, slots).map { item, slot in
                let state = item.isProgramMissing ? String(localized: "Program is missing") : item.isEnabled ? String(localized: "On") : String(localized: "Off")
                return SceneSprite(id: item.id, title: item.displayName, detail: state, slot: slot,
                                   value: item.isProgramMissing ? -1 : item.isEnabled ? 1 : 0)
            }
        } draw: { context, size, palette, sprites, hovered, _ in
            SceneArt.flat(Path(ellipseIn: CGRect(x: size.width * 0.78, y: size.height * 0.55, width: 90, height: 90)),
                          SceneArt.rgb(0.98, 0.74, 0.46), in: context, palette, lift: 0)
            let string = Path { path in
                path.move(to: CGPoint(x: 0, y: size.height * 0.16))
                path.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.16), control: CGPoint(x: size.width / 2, y: size.height * 0.42))
            }
            context.stroke(string, with: .color(palette.ink), lineWidth: 1)
            for sprite in sprites { Self.lantern(sprite, size: size, isHovered: sprite.id == hovered, in: context, palette) }
        }
    }

    private static func lantern(_ sprite: SceneSprite, size: CGSize, isHovered: Bool, in context: GraphicsContext, _ palette: Zen.Palette) {
        let slot = sprite.slot, t = slot.x / size.width
        // Where the string passes over this lantern.
        let hook = 0.16 * size.height * (1 - 2 * t * (1 - t)) + 0.42 * size.height * 2 * t * (1 - t)
        var lantern = context
        lantern.translateBy(x: slot.x, y: hook)
        lantern.rotate(by: .degrees(isHovered ? 10 : 0))
        let drop = slot.radius * 0.8, width = slot.radius * 1.4, height = slot.radius * 1.9
        lantern.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: drop)) }, with: .color(palette.ink), lineWidth: 1)
        let body = Path(ellipseIn: CGRect(x: -width / 2, y: drop, width: width, height: height))
        let isLit = sprite.value > 0, isTorn = sprite.value < 0
        if isLit {
            lantern.fill(Path(ellipseIn: CGRect(x: -width * 1.4, y: drop - height * 0.5, width: width * 2.8, height: height * 2)),
                         with: .radialGradient(Gradient(colors: [SceneArt.rgb(1, 0.78, 0.4).opacity(0.5), .clear]),
                                               center: CGPoint(x: 0, y: drop + height / 2), startRadius: 0, endRadius: width * 1.4))
        }
        let color = isLit ? SceneArt.rgb(0.92, 0.30, 0.20) : isTorn ? SceneArt.rgb(0.40, 0.34, 0.36) : SceneArt.rgb(0.55, 0.38, 0.42)
        SceneArt.flat(body, color, in: lantern, palette)
        for rib in [-0.25, 0.0, 0.25] {
            lantern.stroke(Path(ellipseIn: CGRect(x: -width * (0.5 - abs(rib)), y: drop + 1, width: width * (1 - 2 * abs(rib)), height: height - 2)),
                           with: .color(palette.ink.opacity(0.35)), lineWidth: 0.6)
        }
        if isTorn {
            lantern.stroke(Path { $0.move(to: CGPoint(x: -width * 0.2, y: drop + 2)); $0.addLine(to: CGPoint(x: 0, y: drop + height * 0.5)); $0.addLine(to: CGPoint(x: -width * 0.1, y: drop + height - 2)) },
                           with: .color(palette.ink), lineWidth: 1.4)
        }
        for cap in [drop - 2, drop + height - 2] {
            SceneArt.flat(Path(CGRect(x: -width * 0.25, y: cap, width: width * 0.5, height: 4)), SceneArt.rgb(0.18, 0.14, 0.12), in: lantern, palette, lift: 1)
        }
    }
}
