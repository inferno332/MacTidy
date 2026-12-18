// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The sky over the garden is the Mac's weather: more clouds as memory fills,
/// faster wind as the processor works, a hotter sun when it is busy.
/// Clicking the sun opens Processes.
struct Sky: View {
    @Environment(LiveModel.self) private var live
    let open: (Page) -> Void

    var body: some View {
        let cpu = live.metrics?.cpuPercent ?? 0, memory = live.metrics?.memory?.percent ?? 0
        SceneBand(page: .status, height: 120) { size in
            let percent = { (value: Double) in (value / 100).formatted(.percent.precision(.fractionLength(0))) }
            return [SceneSprite(id: "sun", title: String(localized: "CPU") + " " + percent(cpu),
                                detail: String(localized: "Memory") + " " + percent(memory),
                                slot: .init(x: size.width * 0.84, y: size.height * 0.36, radius: 26), value: cpu)]
        } tap: { _ in
            open(.processes)
        } draw: { context, _, palette, sprites, hovered in
            if let sun = sprites.first {
                let heat = min(sun.value / 100, 1)
                let color = SceneArt.rgb(0.98, 0.84 - heat * 0.4, 0.40 - heat * 0.2)
                let radius = sun.slot.radius * (sun.id == hovered ? 1.1 : 1)
                SceneArt.flat(Path(ellipseIn: CGRect(x: sun.slot.x - radius, y: sun.slot.y - radius, width: radius * 2, height: radius * 2)), color, in: context, palette)
            }
        } movers: { size, palette, _, _ in
            // One cloud for every eighth of memory in use, at least one; the busier the processor, the stronger the wind.
            let clouds = max(1, Int(memory / 12.5)), wind = 6 + cpu * 0.5
            let span = (size.width / 40).rounded() * 40 + 160
            return (0..<clouds).map { index in
                let scale = 0.8 + Double(index % 3) * 0.25
                return Mover(id: "cloud \(index)", art: "cloud \(scale) \(palette.page)", size: CGSize(width: 110 * scale, height: 70 * scale),
                             path: .drift(y: (size.height * (0.18 + Double(index * 37 % 5) / 5 * 0.35)).rounded(), from: -80, to: span - 80),
                             period: span / 6, phase: (Double(index) * 0.618).truncatingRemainder(dividingBy: 1), rate: wind / 6) { context in
                    Self.cloud(at: .zero, scale: scale, in: context, palette)
                }
            }
        }
    }

    private static func cloud(at center: CGPoint, scale: Double, in context: GraphicsContext, _ palette: Zen.Palette) {
        // One outline around the puffs, not a ring for each.
        let puffs = [(-22.0, 4.0, 14.0), (0, -6, 20), (22, 2, 15), (8, 8, 14)].map { dx, dy, r in
            Path(ellipseIn: CGRect(x: center.x + (dx - r) * scale, y: center.y + (dy - r) * scale, width: 2 * r * scale, height: 2 * r * scale))
        }
        let shape = puffs.dropFirst().reduce(puffs[0]) { $0.union($1) }
        SceneArt.flat(shape, SceneArt.rgb(0.97, 0.96, 0.93), in: context, palette)
    }
}
