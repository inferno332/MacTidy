// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Apps as plants in a bed, taller for larger apps. Clicking one picks it, and
/// the picked plant is lifted out of the soil to show its roots: the data it
/// would leave behind.
struct VegetableBed: View {
    let model: AppsModel

    var body: some View {
        let shown = plants
        SceneBand(page: .apps) { size in
            let slots = SceneSlots.row(weights: shown.map { Double(model.size(of: $0) ?? 0) }, width: size.width, height: size.height,
                                       margin: 24, smallest: 22, largest: 40, baseline: 0.6)
            return zip(shown, slots).map { app, slot in
                let isPicked = model.selectedIDs.contains(app.id)
                return SceneSprite(id: app.id.description, title: app.displayName, detail: model.size(of: app).map(bytes) ?? "",
                                   slot: slot, value: isPicked ? Double(model.leftovers.count) + 1 : 0)
            }
        } tap: { id in
            if let app = shown.first(where: { $0.id.description == id }) { model.selectedIDs = [app.id] }
        } draw: { context, _, palette, sprites, hovered, _ in
            for sprite in sprites { Self.plant(sprite, isHovered: sprite.id == hovered, in: context, palette) }
        }
    }

    /// The largest apps, the picked one always among them, in a steady order.
    private var plants: [InstalledApp] {
        var shown = Array(model.apps.sorted { (model.size(of: $0) ?? 0) > (model.size(of: $1) ?? 0) }.prefix(11))
        for app in model.selectedApps where !shown.contains(app) { shown[shown.count - 1] = app }
        return shown.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    private static func plant(_ sprite: SceneSprite, isHovered: Bool, in context: GraphicsContext, _ palette: Zen.Palette) {
        let slot = sprite.slot, seed = SceneArt.seed(sprite.id), isPicked = sprite.value > 0
        let soil = slot.y + slot.radius * 0.5
        let base = CGPoint(x: slot.x, y: soil - (isPicked ? slot.radius * 1.1 : 0))
        var plant = context
        plant.translateBy(x: base.x, y: base.y)
        plant.rotate(by: .degrees(isHovered && !isPicked ? -6 : 0))
        if isPicked {
            // One root for each piece of data the app leaves behind.
            let roots = min(Int(sprite.value), 12)
            for index in 0..<roots {
                let spread = (Double(index) / Double(max(roots - 1, 1)) - 0.5) * slot.radius * 1.4
                var root = Path()
                root.move(to: .zero)
                root.addQuadCurve(to: CGPoint(x: spread, y: slot.radius * (0.7 + Double(index % 3) * 0.15)),
                                  control: CGPoint(x: spread * 0.2, y: slot.radius * 0.5))
                plant.stroke(root, with: .color(palette.ink), lineWidth: 2.4)
                plant.stroke(root, with: .color(SceneArt.rgb(0.93, 0.86, 0.72)), lineWidth: 1.4)
            }
            SceneArt.flat(ZenGarden.blob(center: CGPoint(x: 0, y: 2), rx: slot.radius * 0.35, ry: slot.radius * 0.14, seed: seed, roughness: 0.3),
                          SceneArt.rgb(0.42, 0.29, 0.20), in: plant, palette)
        }
        let height = slot.radius * 1.8
        var stem = Path()
        stem.move(to: .zero)
        stem.addLine(to: CGPoint(x: 0, y: -height))
        plant.stroke(stem, with: .color(palette.ink), lineWidth: 3)
        plant.stroke(stem, with: .color(SceneArt.rgb(0.40, 0.58, 0.28)), lineWidth: 1.8)
        let greens = [SceneArt.rgb(0.42, 0.64, 0.30), SceneArt.rgb(0.52, 0.72, 0.34), SceneArt.rgb(0.34, 0.55, 0.26)]
        for index in 0..<5 {
            let side = index % 2 == 0 ? -1.0 : 1.0
            let rise = height * (0.25 + Double(index) * 0.17)
            var leaf = plant
            leaf.translateBy(x: 0, y: -rise)
            leaf.rotate(by: .degrees(side * (55 - Double(index) * 6) + seed * 10))
            let length = slot.radius * (0.9 - Double(index) * 0.09)
            SceneArt.flat(Path(ellipseIn: CGRect(x: 0, y: -length * 0.22, width: length, height: length * 0.44)), greens[index % 3], in: leaf, palette)
        }
        SceneArt.flat(Path(ellipseIn: CGRect(x: -slot.radius * 0.28, y: -height - slot.radius * 0.36, width: slot.radius * 0.56, height: slot.radius * 0.5)),
                      greens[1], in: plant, palette)
    }
}
