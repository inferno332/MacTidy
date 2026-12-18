// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Processes as koi in a pond: each of the busiest apps is a fish, larger for
/// more memory and swimming faster for more processor time.
struct KoiPond: View {
    let groups: [ProcessGroup]

    var body: some View {
        let shown = Array(groups.sorted { ($0.cpu, $0.memory) > ($1.cpu, $1.memory) }.prefix(7))
        SceneBand(page: .processes, fps: 12) { size in
            let slots = SceneSlots.row(weights: shown.map { Double($0.memory) }, width: size.width, height: size.height,
                                       margin: 30, smallest: 22, largest: 54, baseline: 0.55)
            return zip(shown, slots).map { group, slot in
                SceneSprite(id: group.id, title: group.name,
                            detail: String(localized: "CPU") + " " + (group.cpu / 100).formatted(.percent.precision(.fractionLength(0))) + " · " + bytes(group.memory),
                            slot: slot, value: group.cpu)
            }
        } draw: { context, size, palette, sprites, hovered, time in
            for (index, pad) in [(0.08, 0.3, 26.0), (0.93, 0.7, 30.0), (0.55, 0.12, 20.0)].enumerated() {
                let center = CGPoint(x: pad.0 * size.width, y: pad.1 * size.height)
                SceneArt.flat(Self.lilyPad(center: center, radius: pad.2, turn: Double(index)), SceneArt.rgb(0.36, 0.56, 0.30), in: context, palette)
            }
            for sprite in sprites {
                Self.fish(sprite, isHovered: sprite.id == hovered, time: time, in: context, palette)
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

    private static func fish(_ sprite: SceneSprite, isHovered: Bool, time: Double, in context: GraphicsContext, _ palette: Zen.Palette) {
        let slot = sprite.slot, seed = SceneArt.seed(sprite.id)
        // Busier apps swim faster; a hovered fish slows to be read.
        let speed = (0.25 + min(sprite.value, 200) / 100 * 0.9) * (isHovered ? 0.25 : 1)
        let angle = time * speed + seed * 2 * .pi
        let rx = slot.radius * 0.9, ry = slot.radius * 0.35
        let position = CGPoint(x: slot.x + cos(angle) * rx, y: slot.y + sin(angle) * ry)
        let heading = atan2(cos(angle) * ry, -sin(angle) * rx)
        let length = slot.radius * 1.5, width = length * 0.36
        var body = context
        body.translateBy(x: position.x, y: position.y)
        body.rotate(by: .radians(heading))
        let sway = sin(time * speed * 7 + seed * 10) * 0.35
        var tail = Path()
        tail.move(to: CGPoint(x: -length * 0.42, y: 0))
        tail.addLine(to: CGPoint(x: -length * 0.72, y: -width * 0.7 + sway * width))
        tail.addLine(to: CGPoint(x: -length * 0.62, y: sway * width * 0.5))
        tail.addLine(to: CGPoint(x: -length * 0.72, y: width * 0.7 + sway * width))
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
