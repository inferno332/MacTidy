// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// MacTidy's picture: raked sand around stones. Fallen leaves are what can be
/// cleaned, and the rake lines wander as there is more of it. At `disorder` 0
/// the garden is swept: no leaves, straight lines.
///
/// Drawn with Canvas from a fixed seed, so it costs one draw per change and
/// looks the same every time. Animating `disorder` sweeps the garden.
struct ZenGarden: View, Animatable {
    /// 0 is tidy, 1 is as untidy as the picture gets.
    var disorder: Double
    var stones: [Stone] = Stone.trio
    @Environment(\.colorScheme) private var scheme

    nonisolated var animatableData: Double {
        get { disorder }
        set { disorder = newValue }
    }

    /// A stone, placed in unit coordinates of the garden's width and height.
    struct Stone {
        let x: Double, y: Double
        /// Radius as a share of the garden's height.
        let size: Double
    }

    var body: some View {
        Canvas { context, size in
            let palette = Zen.Palette(scheme)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.sand))
            let placed = stones.map { stone in
                (center: CGPoint(x: stone.x * size.width, y: stone.y * size.height), radius: stone.size * size.height)
            }
            let spacing = max(7, size.height / 22)
            let rings = 5
            drawLines(in: context, size: size, stones: placed, spacing: spacing, rings: rings, color: palette.rake)
            for stone in placed { drawRings(in: context, stone: stone, spacing: spacing, rings: rings, color: palette.rake) }
            for stone in placed { drawStone(in: context, stone: stone, palette: palette) }
            drawLeaves(in: context, size: size, stones: placed, palette: palette)
        }
        .accessibilityHidden(true)
    }

    // MARK: Drawing

    private func wobble(_ x: Double, _ line: Double) -> Double {
        // Smooth, fixed noise: a few sine waves with unrelated periods.
        sin(x / 37 + line * 1.7) * 0.6 + sin(x / 13 + line * 0.9) * 0.3 + sin(x / 71 - line * 2.3) * 0.4
    }

    private func drawLines(in context: GraphicsContext, size: CGSize, stones: [(center: CGPoint, radius: Double)],
                           spacing: Double, rings: Int, color: Color) {
        let amplitude = disorder * spacing * 0.45
        var path = Path()
        var line = 0.0
        var y = spacing / 2
        while y < size.height {
            var drawing = false
            var x = 0.0
            while x <= size.width {
                let point = CGPoint(x: x, y: y + wobble(x, line) * amplitude)
                let inside = stones.contains { hypot(point.x - $0.center.x, point.y - $0.center.y) < $0.radius + Double(rings) * spacing + spacing * 0.5 }
                if inside {
                    drawing = false
                } else if drawing {
                    path.addLine(to: point)
                } else {
                    path.move(to: point)
                    drawing = true
                }
                x += 4
            }
            y += spacing
            line += 1
        }
        context.stroke(path, with: .color(color), lineWidth: 1)
    }

    private func drawRings(in context: GraphicsContext, stone: (center: CGPoint, radius: Double), spacing: Double, rings: Int, color: Color) {
        let amplitude = disorder * spacing * 0.35
        var path = Path()
        for ring in 1...rings {
            let radius = stone.radius + Double(ring) * spacing
            let steps = max(48, Int(radius / 2))
            for step in 0...steps {
                let angle = Double(step) / Double(steps) * 2 * .pi
                // Whole periods around the circle, so each ring closes without a seam.
                let r = radius + (sin(3 * angle + Double(ring)) * 0.6 + sin(5 * angle - Double(ring) * 1.3) * 0.4) * amplitude
                let point = CGPoint(x: stone.center.x + cos(angle) * r, y: stone.center.y + sin(angle) * r)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        context.stroke(path, with: .color(color), lineWidth: 1)
    }

    private func drawStone(in context: GraphicsContext, stone: (center: CGPoint, radius: Double), palette: Zen.Palette) {
        let rect = CGRect(x: stone.center.x - stone.radius, y: stone.center.y - stone.radius * 0.8,
                          width: stone.radius * 2, height: stone.radius * 1.6)
        let shape = Path(ellipseIn: rect)
        var shadow = context
        shadow.translateBy(x: stone.radius * 0.12, y: stone.radius * 0.18)
        shadow.fill(shape, with: .color(palette.shadow))
        context.fill(shape, with: .linearGradient(Gradient(colors: [palette.stoneLight, palette.stone]),
                                                  startPoint: CGPoint(x: rect.minX, y: rect.minY),
                                                  endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
        // A patch of moss on top.
        let moss = CGRect(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.08,
                          width: rect.width * 0.42, height: rect.height * 0.3)
        context.fill(Path(ellipseIn: moss), with: .color(palette.moss.opacity(0.85)))
    }

    private func drawLeaves(in context: GraphicsContext, size: CGSize, stones: [(center: CGPoint, radius: Double)], palette: Zen.Palette) {
        let count = Int((disorder * 46).rounded())
        guard count > 0 else { return }
        var generator = SeededNumbers(seed: 7)
        for index in 0..<46 {
            let x = generator.next() * size.width, y = generator.next() * size.height
            let angle = generator.next() * .pi, length = 5 + generator.next() * 6, tone = generator.next()
            guard index < count, !stones.contains(where: { hypot(x - $0.center.x, y - $0.center.y) < $0.radius }) else { continue }
            var leaf = context
            leaf.translateBy(x: x, y: y)
            leaf.rotate(by: .radians(angle))
            let shape = Path(ellipseIn: CGRect(x: -length / 2, y: -length / 4.5, width: length, height: length / 2.25))
            leaf.fill(shape, with: .color(tone < 0.5 ? palette.leaf : palette.leafDark))
        }
    }
}

extension ZenGarden.Stone {
    /// The arrangement used across the app: a large stone, a small one near it, and one apart.
    static let trio = [
        ZenGarden.Stone(x: 0.72, y: 0.5, size: 0.16),
        ZenGarden.Stone(x: 0.79, y: 0.74, size: 0.07),
        ZenGarden.Stone(x: 0.22, y: 0.38, size: 0.1),
    ]
}

/// Repeatable numbers in 0..<1, so the leaves fall in the same places every time.
private struct SeededNumbers {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}

/// The garden's colors and voice, shared by every page that shows it.
enum Zen {
    struct Palette {
        let sand, rake, stone, stoneLight, shadow, moss, leaf, leafDark: Color

        init(_ scheme: ColorScheme) {
            if scheme == .dark {
                sand = Color(red: 0.17, green: 0.16, blue: 0.14)
                rake = Color(red: 0.27, green: 0.25, blue: 0.22)
                stone = Color(red: 0.24, green: 0.25, blue: 0.24)
                stoneLight = Color(red: 0.42, green: 0.42, blue: 0.40)
                shadow = .black.opacity(0.45)
                moss = Color(red: 0.36, green: 0.47, blue: 0.30)
                leaf = Color(red: 0.69, green: 0.45, blue: 0.24)
                leafDark = Color(red: 0.55, green: 0.30, blue: 0.20)
            } else {
                sand = Color(red: 0.93, green: 0.90, blue: 0.84)
                rake = Color(red: 0.80, green: 0.76, blue: 0.68)
                stone = Color(red: 0.36, green: 0.37, blue: 0.36)
                stoneLight = Color(red: 0.58, green: 0.58, blue: 0.56)
                shadow = .black.opacity(0.18)
                moss = Color(red: 0.42, green: 0.54, blue: 0.33)
                leaf = Color(red: 0.80, green: 0.52, blue: 0.26)
                leafDark = Color(red: 0.66, green: 0.34, blue: 0.22)
            }
        }
    }

    /// How untidy the garden looks for an amount that can be cleaned: 50 GB and more is the most.
    static func disorder(for bytes: Int64) -> Double {
        min(1, max(0, Double(bytes) / 50_000_000_000)).squareRoot()
    }
}
