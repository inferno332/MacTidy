// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// A wooden bench with the tools on it: a cup that steams while the Mac is kept
/// awake, and one paper disc for each connected drive.
struct Workbench: View {
    @Environment(ToolsModel.self) private var model

    var body: some View {
        let drives = Array(model.drives.prefix(6)), isAwake = model.awake.isOn
        SceneBand(page: .tools, height: 120) { size in
            var sprites = [SceneSprite(id: "awake", title: String(localized: "Keep Mac Awake"), detail: isAwake ? String(localized: "On") : String(localized: "Off"),
                                       slot: .init(x: size.width * 0.22, y: size.height * 0.62, radius: 22), value: isAwake ? 1 : 0)]
            for (index, drive) in drives.enumerated() {
                sprites.append(SceneSprite(id: drive.id.path, title: drive.name, slot: .init(x: size.width * (0.5 + Double(index) * 0.08), y: size.height * 0.66, radius: 18)))
            }
            return sprites
        } draw: { context, size, palette, sprites, hovered in
            // A ruler and a pencil, always on the bench.
            let ruler = Path(CGRect(x: size.width * 0.66, y: size.height * 0.7, width: 180, height: 16))
            SceneArt.flat(ruler, SceneArt.rgb(0.95, 0.85, 0.52), in: context, palette)
            for tick in 1..<18 {
                let x = size.width * 0.66 + Double(tick) * 10
                context.stroke(Path { $0.move(to: CGPoint(x: x, y: size.height * 0.7)); $0.addLine(to: CGPoint(x: x, y: size.height * 0.7 + (tick % 5 == 0 ? 9 : 5))) },
                               with: .color(palette.ink), lineWidth: 0.8)
            }
            var pencil = context
            pencil.translateBy(x: size.width * 0.72, y: size.height * 0.42)
            pencil.rotate(by: .degrees(-12))
            SceneArt.flat(Path(CGRect(x: 0, y: 0, width: 110, height: 10)), SceneArt.rgb(0.30, 0.48, 0.62), in: pencil, palette)
            SceneArt.flat(Path { $0.move(to: CGPoint(x: 110, y: 0)); $0.addLine(to: CGPoint(x: 126, y: 5)); $0.addLine(to: CGPoint(x: 110, y: 10)); $0.closeSubpath() },
                          SceneArt.rgb(0.93, 0.82, 0.64), in: pencil, palette, lift: 1)
            for sprite in sprites {
                let slot = sprite.slot, lift = sprite.id == hovered ? 5.0 : 0, r = slot.radius
                if sprite.id == "awake" {
                    SceneArt.flat(Path(roundedRect: CGRect(x: slot.x - r * 0.8, y: slot.y - lift - r * 0.8, width: r * 1.6, height: r * 1.6), cornerRadius: 5),
                                  SceneArt.rgb(0.94, 0.90, 0.82), in: context, palette, lift: 3 + lift)
                    context.stroke(Path(ellipseIn: CGRect(x: slot.x + r * 0.6, y: slot.y - lift - r * 0.4, width: r * 0.7, height: r * 0.8)), with: .color(palette.ink), lineWidth: 2.4)
                } else {
                    SceneArt.flat(Path(ellipseIn: CGRect(x: slot.x - r, y: slot.y - lift - r, width: r * 2, height: r * 2)), SceneArt.rgb(0.70, 0.74, 0.78), in: context, palette, lift: 3 + lift)
                    SceneArt.flat(Path(ellipseIn: CGRect(x: slot.x - r * 0.25, y: slot.y - lift - r * 0.25, width: r * 0.5, height: r * 0.5)), SceneArt.rgb(0.30, 0.24, 0.20), in: context, palette, lift: 0)
                }
            }
        } movers: { _, palette, sprites, _ in
            // Steam rises from the cup while the Mac is kept awake.
            guard let cup = sprites.first(where: { $0.id == "awake" }), cup.value > 0 else { return [] }
            let r = cup.slot.radius
            return (0..<3).map { (index: Int) -> Mover in
                let x: Double = cup.slot.x + (Double(index) - 1) * r * 0.4
                let from = CGPoint(x: x, y: cup.slot.y - r * 1.1)
                return Mover(id: "steam \(index)", art: "steam \(palette.page)", size: CGSize(width: 16, height: 24),
                             path: .rise(from: from, height: r * 1.4), period: 1.8, phase: Double(index) / 3) { context in
                    Self.steam(in: context, palette)
                }
            }
        }
    }

    private static func steam(in context: GraphicsContext, _ palette: Zen.Palette) {
        var steam = Path()
        steam.move(to: CGPoint(x: 0, y: 10))
        steam.addQuadCurve(to: CGPoint(x: 0, y: -10), control: CGPoint(x: 6, y: 0))
        context.stroke(steam, with: .color(palette.lip), lineWidth: 2)
    }
}
