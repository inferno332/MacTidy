// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// A spring nursery: an app with an update is a closed bud, and it opens into
/// a flower once updated. Apps already up to date flower in the back.
struct Nursery: View {
    let model: UpdatesModel

    var body: some View {
        let buds = Array(model.visible.prefix(10)), blooms = Array(model.upToDate.prefix(max(0, 14 - buds.count)))
        SceneBand(page: .updates, height: 150) { size in
            let slots = SceneSlots.row(weights: buds.map { _ in 2 } + blooms.map { _ in 1 }, width: size.width, height: size.height,
                                       margin: 20, smallest: 12, largest: 22, baseline: 0.62)
            let budSprites = zip(buds, slots).map { update, slot in
                let progress = model.progress[update.id]
                return SceneSprite(id: update.id, title: update.name, detail: "\(update.current) → \(update.latest)", slot: slot,
                                   value: progress == .updated ? 1 : progress == .updating ? 0.5 : 0)
            }
            let bloomSprites = zip(blooms, slots.dropFirst(buds.count)).map { app, slot in
                SceneSprite(id: app.id.description, title: app.displayName, detail: String(localized: "Up to date"), slot: slot, value: 1)
            }
            return budSprites + bloomSprites
        } draw: { context, _, palette, sprites, hovered, _ in
            for sprite in sprites { Self.flower(sprite, isHovered: sprite.id == hovered, in: context, palette) }
        }
    }

    private static func flower(_ sprite: SceneSprite, isHovered: Bool, in context: GraphicsContext, _ palette: Zen.Palette) {
        let slot = sprite.slot, top = CGPoint(x: slot.x, y: slot.y - slot.radius * 1.2 - (isHovered ? 4 : 0))
        var stem = Path()
        stem.move(to: CGPoint(x: slot.x, y: slot.y + slot.radius))
        stem.addQuadCurve(to: top, control: CGPoint(x: slot.x - slot.radius * 0.4, y: slot.y))
        context.stroke(stem, with: .color(palette.ink), lineWidth: 2.6)
        context.stroke(stem, with: .color(SceneArt.rgb(0.42, 0.62, 0.30)), lineWidth: 1.6)
        var leaf = context
        leaf.translateBy(x: slot.x - slot.radius * 0.2, y: slot.y + slot.radius * 0.2)
        leaf.rotate(by: .degrees(-30))
        SceneArt.flat(Path(ellipseIn: CGRect(x: 0, y: -slot.radius * 0.2, width: slot.radius * 0.9, height: slot.radius * 0.4)),
                      SceneArt.rgb(0.48, 0.68, 0.32), in: leaf, palette)
        let pink = SceneArt.rgb(0.96, 0.62, 0.66), deep = SceneArt.rgb(0.86, 0.38, 0.46)
        let opened = sprite.value, petal = slot.radius * 0.7
        if opened >= 1 {
            for index in 0..<5 {
                var each = context
                each.translateBy(x: top.x, y: top.y)
                each.rotate(by: .degrees(Double(index) * 72))
                SceneArt.flat(Path(ellipseIn: CGRect(x: -petal * 0.35, y: -petal, width: petal * 0.7, height: petal)), pink, in: each, palette, lift: 1.5)
            }
            SceneArt.flat(Path(ellipseIn: CGRect(x: top.x - petal * 0.28, y: top.y - petal * 0.28, width: petal * 0.56, height: petal * 0.56)),
                          SceneArt.rgb(0.98, 0.80, 0.36), in: context, palette, lift: 1)
        } else {
            // A bud, a little open while the update runs.
            let width = petal * (0.8 + opened * 0.6)
            SceneArt.flat(Path(ellipseIn: CGRect(x: top.x - width / 2, y: top.y - petal * 1.2, width: width, height: petal * 1.4)), deep, in: context, palette)
            SceneArt.flat(Path { $0.move(to: CGPoint(x: top.x - width / 2, y: top.y)); $0.addLine(to: CGPoint(x: top.x, y: top.y - petal * 0.6)); $0.addLine(to: CGPoint(x: top.x + width / 2, y: top.y)); $0.closeSubpath() },
                          SceneArt.rgb(0.42, 0.62, 0.30), in: context, palette, lift: 1)
        }
    }
}
