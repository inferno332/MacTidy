// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The folder's largest items as terraced hills, wider for more space.
/// Clicking a folder's hill walks into it.
struct RiceTerraces: View {
    let model: DiskModel

    var body: some View {
        let shown = Array(model.entries.sorted { $0.size > $1.size }.prefix(9))
        SceneBand(page: .disk, height: 150) { size in
            let slots = SceneSlots.row(weights: shown.map { Double($0.size) }, width: size.width, height: size.height,
                                       margin: 16, smallest: 16, largest: 70, baseline: 0.82)
            return zip(shown, slots).map { entry, slot in
                SceneSprite(id: entry.id, title: entry.name, detail: bytes(entry.size), slot: slot, value: entry.isDir ? 1 : 0)
            }
        } tap: { id in
            if let entry = shown.first(where: { $0.id == id }), entry.isDir { model.open(entry) }
        } draw: { context, size, palette, sprites, hovered, _ in
            let tones = [SceneArt.rgb(0.44, 0.58, 0.26), SceneArt.rgb(0.56, 0.68, 0.30), SceneArt.rgb(0.68, 0.76, 0.36), SceneArt.rgb(0.82, 0.78, 0.42)]
            for sprite in sprites {
                let slot = sprite.slot, lift = sprite.id == hovered ? 4.0 : 0
                // A file is one low field; a folder rises in steps.
                let steps = sprite.value > 0 ? 4 : 1
                for step in 0..<steps {
                    let shrink = 1 - Double(step) * 0.2
                    let width = slot.radius * 2 * shrink, top = slot.y - lift - Double(step + 1) * slot.radius * 0.32
                    var field = Path()
                    field.move(to: CGPoint(x: slot.x - width / 2, y: size.height + 4))
                    field.addQuadCurve(to: CGPoint(x: slot.x + width / 2, y: size.height + 4), control: CGPoint(x: slot.x, y: top - slot.radius * 0.3))
                    field.closeSubpath()
                    ZenGarden.cut(field, tones[step % tones.count], lift: 2, in: context, palette)
                }
            }
        }
    }
}
