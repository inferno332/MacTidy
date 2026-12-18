// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// A bonsai with one pad of leaves for each task. A task run in the last month
/// is a neat, trimmed pad; one not run is shaggy and overgrown.
struct Bonsai: View {
    let lastRun: [MaintenanceTask: Date]

    var body: some View {
        let tasks = MaintenanceTask.allCases
        SceneBand(page: .maintenance, height: 150) { size in
            let center = size.width / 2
            return tasks.enumerated().map { index, task in
                // A crown that is widest at the bottom, with pads on both sides of the trunk.
                let offset = Double(index) - Double(tasks.count - 1) / 2, span = min(size.width * 0.07, 60)
                let slot = SceneSlots.Slot(x: center + offset * span, y: size.height * (0.24 + 0.36 * pow(abs(offset) / 4.5, 1.6) + (index % 2 == 0 ? 0 : 0.1)),
                                           radius: 18)
                let date = lastRun[task]
                let detail = date.map { String(localized: "Last run \($0.formatted(.relative(presentation: .named)))") } ?? String(localized: "Not run yet")
                let isTrimmed = date.map { $0 > .now.addingTimeInterval(-30 * 86_400) } ?? false
                return SceneSprite(id: "\(task)", title: task.title, detail: detail, slot: slot, value: isTrimmed ? 1 : 0)
            }
        } draw: { context, size, palette, sprites, hovered, _ in
            let root = CGPoint(x: size.width / 2, y: size.height * 0.86)
            for sprite in sprites {
                var branch = Path()
                branch.move(to: root)
                branch.addQuadCurve(to: CGPoint(x: sprite.slot.x, y: sprite.slot.y), control: CGPoint(x: (root.x + sprite.slot.x) / 2, y: root.y - 10))
                context.stroke(branch, with: .color(palette.ink), lineWidth: 5)
                context.stroke(branch, with: .color(palette.bark), lineWidth: 3.6)
            }
            var pot = Path()
            pot.move(to: CGPoint(x: root.x - 70, y: root.y - 4))
            pot.addLine(to: CGPoint(x: root.x + 70, y: root.y - 4))
            pot.addLine(to: CGPoint(x: root.x + 56, y: size.height + 2))
            pot.addLine(to: CGPoint(x: root.x - 56, y: size.height + 2))
            pot.closeSubpath()
            SceneArt.flat(pot, SceneArt.rgb(0.30, 0.40, 0.52), in: context, palette)
            for sprite in sprites {
                let slot = sprite.slot, isTrimmed = sprite.value > 0, grow = sprite.id == hovered ? 1.12 : 1
                let pad = ZenGarden.blob(center: CGPoint(x: slot.x, y: slot.y), rx: slot.radius * (isTrimmed ? 1.3 : 1.7) * grow,
                                         ry: slot.radius * (isTrimmed ? 0.6 : 0.95) * grow, seed: SceneArt.seed(sprite.id) * 7,
                                         roughness: isTrimmed ? 0.05 : 0.45)
                SceneArt.flat(pad, isTrimmed ? palette.moss : palette.moss.opacity(0.75), in: context, palette)
            }
        }
    }
}
