// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Processes as koi in a pond: each of the busiest apps is a fish, larger for
/// more memory and swimming faster for more processor time.
struct KoiPond: View {
    let groups: [ProcessGroup]

    var body: some View {
        // The largest apps, in a steady order, so fish do not jump between places as readings change.
        let shown = groups.sorted { $0.memory > $1.memory }.prefix(7).sorted { $0.name < $1.name }
        SceneBand(page: .processes) { size in
            let slots = SceneSlots.row(weights: shown.map { Double($0.memory) }, width: size.width, height: size.height,
                                       margin: 30, smallest: 22, largest: 54, baseline: 0.55)
            return zip(shown, slots).map { group, slot in
                SceneSprite(id: group.id, title: group.name,
                            detail: String(localized: "CPU") + " " + (group.cpu / 100).formatted(.percent.precision(.fractionLength(0))) + " · " + bytes(group.memory),
                            slot: slot, value: group.cpu)
            }
        } draw: { context, size, palette, _, _ in
            for (index, pad) in [(0.08, 0.3, 26.0), (0.93, 0.7, 30.0), (0.55, 0.12, 20.0)].enumerated() {
                let center = CGPoint(x: pad.0 * size.width, y: pad.1 * size.height)
                SceneArt.flat(Self.lilyPad(center: center, radius: pad.2, turn: Double(index)), SceneArt.rgb(0.36, 0.56, 0.30), in: context, palette)
            }
        } movers: { _, palette, sprites, hovered in
            sprites.map { sprite in
                // Rounded, so small changes in memory do not restart the swim.
                let step = { (value: Double) in (value / 6).rounded() * 6 }
                let slot = SceneSlots.Slot(x: step(sprite.slot.x), y: step(sprite.slot.y), radius: step(sprite.slot.radius))
                let length = slot.radius * 1.5, seed = SceneArt.seed(sprite.id)
                // Busier apps swim faster; a hovered fish slows to be read.
                let speed = (0.25 + min(sprite.value, 200) / 100 * 0.9) * (sprite.id == hovered ? 0.25 : 1)
                return Mover(id: sprite.id, art: "koi \(sprite.id) \(length) \(palette.page)",
                             size: CGSize(width: length * 1.6, height: length * 0.9),
                             path: .swim(center: CGPoint(x: slot.x, y: slot.y), rx: slot.radius * 0.9, ry: slot.radius * 0.35),
                             period: 2 * .pi / 0.25, phase: seed, rate: speed / 0.25) { context in
                    Self.fish(length: length, seed: seed, in: context, palette)
                }
            }
        }
    }

    private static func lilyPad(center: CGPoint, radius: Double, turn: Double) -> Path {
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .radians(turn + 0.3), endAngle: .radians(turn + 2 * .pi - 0.3), clockwise: false)
        path.closeSubpath()
        return path
    }

    private static func fish(length: Double, seed: Double, in context: GraphicsContext, _ palette: Zen.Palette) {
        let width = length * 0.36
        var body = context
        body.translateBy(x: length * 0.1, y: 0)
        var tail = Path()
        tail.move(to: CGPoint(x: -length * 0.42, y: 0))
        tail.addLine(to: CGPoint(x: -length * 0.72, y: -width * 0.7))
        tail.addLine(to: CGPoint(x: -length * 0.62, y: 0))
        tail.addLine(to: CGPoint(x: -length * 0.72, y: width * 0.7))
        tail.closeSubpath()
        let white = SceneArt.rgb(0.97, 0.94, 0.88), orange = SceneArt.rgb(0.93, 0.45, 0.16), red = SceneArt.rgb(0.80, 0.18, 0.14)
        SceneArt.flat(tail, orange, in: body, palette, lift: 3)
        for side in [-1.0, 1.0] {
            let fin = Path(ellipseIn: CGRect(x: length * 0.02, y: side > 0 ? width * 0.25 : -width * 0.75, width: length * 0.2, height: width * 0.5))
            SceneArt.flat(fin, white, in: body, palette, lift: 3)
        }
        SceneArt.flat(Path(ellipseIn: CGRect(x: -length / 2, y: -width / 2, width: length, height: width)), white, in: body, palette, lift: 4)
        // Each fish has its own pattern of patches.
        let patches = seed < 0.5 ? [orange, red] : [red, orange]
        for (index, color) in patches.enumerated() {
            let x = -length * (0.25 - Double(index) * 0.3 + seed * 0.1)
            body.fill(ZenGarden.blob(center: CGPoint(x: x, y: (seed - 0.5) * width * 0.3), rx: length * 0.16, ry: width * 0.34,
                                     seed: seed * 10 + Double(index), roughness: 0.2), with: .color(color))
        }
        body.fill(Path(ellipseIn: CGRect(x: length * 0.3, y: -width * 0.22, width: 3, height: 3)), with: .color(palette.ink))
        body.fill(Path(ellipseIn: CGRect(x: length * 0.3, y: width * 0.22 - 3, width: 3, height: 3)), with: .color(palette.ink))
    }
}
