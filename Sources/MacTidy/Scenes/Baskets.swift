// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Each recent move to the Trash as a basket of swept leaves, fuller for more space.
struct Baskets: View {
    let batches: [HistoryBatch]

    var body: some View {
        let shown = Array(batches.sorted { $0.date < $1.date }.suffix(9))
        SceneBand(page: .history, height: 140) { size in
            let slots = SceneSlots.row(weights: shown.map { Double($0.size) }, width: size.width, height: size.height,
                                       margin: 24, smallest: 18, largest: 36, baseline: 0.66)
            return zip(shown, slots).map { batch, slot in
                SceneSprite(id: batch.id.uuidString, title: batch.title,
                            detail: batch.date.formatted(date: .abbreviated, time: .omitted) + " · " + bytes(batch.size), slot: slot,
                            value: Double(batch.size))
            }
        } draw: { context, _, palette, sprites, hovered, _ in
            let top = sprites.map(\.value).max() ?? 1
            for sprite in sprites {
                let slot = sprite.slot, lift = sprite.id == hovered ? 4.0 : 0, r = slot.radius
                let fill = 0.3 + 0.7 * (top > 0 ? (sprite.value / top).squareRoot() : 0)
                let rim = slot.y - lift
                // Leaves heaped above the rim.
                SceneArt.flat(ZenGarden.blob(center: CGPoint(x: slot.x, y: rim), rx: r * 0.9, ry: r * 0.55 * fill, seed: SceneArt.seed(sprite.id) * 9, roughness: 0.35),
                              palette.leaf, in: context, palette)
                var basket = Path()
                basket.move(to: CGPoint(x: slot.x - r, y: rim))
                basket.addLine(to: CGPoint(x: slot.x + r, y: rim))
                basket.addLine(to: CGPoint(x: slot.x + r * 0.75, y: rim + r))
                basket.addLine(to: CGPoint(x: slot.x - r * 0.75, y: rim + r))
                basket.closeSubpath()
                SceneArt.flat(basket, palette.wicker, in: context, palette)
                for row in 1..<4 {
                    let y = rim + r * Double(row) / 4
                    context.stroke(Path { $0.move(to: CGPoint(x: slot.x - r * (1 - 0.25 * Double(row) / 4), y: y)); $0.addLine(to: CGPoint(x: slot.x + r * (1 - 0.25 * Double(row) / 4), y: y)) },
                                   with: .color(palette.ink.opacity(0.4)), lineWidth: 0.7)
                }
            }
        }
    }
}
