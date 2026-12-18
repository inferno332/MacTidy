// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// MacTidy's picture: a zen garden in cut paper. Layers of sand-colored paper
/// lie in raked waves, paper pools ring the stones, and paper leaves have fallen
/// on top. The leaves are what can be cleaned, and the waves wander as there is
/// more of it. At `disorder` 0 the garden is swept: no leaves, even waves.
///
/// Drawn with Canvas from fixed numbers, so it looks the same every time and
/// costs one draw per change. Animating `disorder` sweeps the garden.
struct ZenGarden: View, Animatable {
    /// 0 is tidy, 1 is as untidy as the picture gets.
    var disorder: Double
    var stones: [Stone] = Stone.trio
    /// The maple in the top corner, the garden's one landmark. Off where the garden is small.
    var showsMaple = true
    /// The fallen leaves. Off where a `LeafCarpet` lies on the garden instead.
    var showsLeaves = true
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

    private typealias Placed = (center: CGPoint, radius: Double, seed: Double)

    var body: some View {
        Canvas { context, size in
            let palette = Zen.Palette(scheme)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.bands[0]))
            let placed: [Placed] = stones.enumerated().map { index, stone in
                (CGPoint(x: stone.x * size.width, y: stone.y * size.height), stone.size * size.height, Double(index) * 2.1 + 0.7)
            }
            drawBands(in: context, size: size, palette: palette)
            drawPools(in: context, stones: placed, palette: palette)
            for stone in placed { drawStone(in: context, stone: stone, palette: palette) }
            if showsLeaves { drawLeaves(in: context, size: size, stones: placed, palette: palette) }
            if showsMaple { drawMaple(in: context, size: size, palette: palette) }
        }
        .accessibilityHidden(true)
    }

    // MARK: Paper layers

    /// Lays one cut piece of card: a warm shadow that falls away from the light
    /// (top left) and widens with `lift`, the printed ink, a pale lip only on the
    /// edges that face the light, and a thin ink line at the cut.
    static func cut(_ shape: Path, _ ink: Color, lift: Double, in context: GraphicsContext, _ palette: Zen.Palette, edge: Bool = true) {
        var shadow = context
        shadow.addFilter(.shadow(color: palette.shadow, radius: lift * 1.1, x: lift * 0.7, y: lift))
        shadow.fill(shape, with: .color(ink))
        guard edge else { return }
        var lip = context
        lip.clip(to: shape)
        lip.translateBy(x: 1, y: 1)
        lip.stroke(shape, with: .color(palette.lip), lineWidth: 1.6)
        context.stroke(shape, with: .color(palette.ink), lineWidth: 0.8)
    }

    /// Smooth, fixed unevenness: a few sine waves with unrelated periods.
    private func unevenness(_ x: Double, _ seed: Double) -> Double {
        sin(x * 0.051 + seed * 1.7) * 0.5 + sin(x * 0.13 + seed * 0.9) * 0.3 + sin(x * 0.023 - seed * 2.3) * 0.6
    }

    /// Sheets of paper laid from the top down, each with a raked, wavy top edge.
    private func drawBands(in context: GraphicsContext, size: CGSize, palette: Zen.Palette) {
        let count = 7
        let step = size.height / Double(count)
        let swell = step * 0.16
        for index in 1..<count {
            let top = Double(index) * step
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            var x = 0.0
            while x <= size.width + 6 {
                let raked = sin(x / size.width * .pi * 5 + Double(index) * 0.6) * swell
                let y = top + raked + unevenness(x, Double(index)) * step * 0.45 * disorder
                path.addLine(to: CGPoint(x: x, y: y))
                x += 6
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
            let tone = palette.bands[index % palette.bands.count]
            Self.cut(path, tone, lift: 2, in: context, palette)
        }
    }

    /// An uneven round shape, as if cut by hand.
    static func blob(center: CGPoint, rx: Double, ry: Double, seed: Double, roughness: Double) -> Path {
        let count = 14
        let points = (0..<count).map { index -> CGPoint in
            let angle = Double(index) / Double(count) * 2 * .pi
            let scale = 1 + (sin(angle * 3 + seed) * 0.6 + sin(angle * 5 - seed * 1.3) * 0.4) * roughness
            return CGPoint(x: center.x + cos(angle) * rx * scale, y: center.y + sin(angle) * ry * scale)
        }
        func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        var path = Path()
        path.move(to: middle(points[count - 1], points[0]))
        for index in 0..<count {
            path.addQuadCurve(to: middle(points[index], points[(index + 1) % count]), control: points[index])
        }
        path.closeSubpath()
        return path
    }

    /// Rings of paper around each stone, the largest first so the smaller ones lie on top.
    private func drawPools(in context: GraphicsContext, stones: [Placed], palette: Zen.Palette) {
        let rings = 3
        for ring in stride(from: rings, through: 1, by: -1) {
            for stone in stones {
                let radius = stone.radius * (1 + Double(ring) * 0.55)
                let shape = Self.blob(center: stone.center, rx: radius * 1.15, ry: radius * 0.92,
                                 seed: stone.seed + Double(ring), roughness: 0.03 + disorder * 0.09)
                let tone = palette.pools[(ring - 1) % palette.pools.count]
                Self.cut(shape, tone, lift: 2.5, in: context, palette)
            }
        }
    }

    private func drawStone(in context: GraphicsContext, stone: Placed, palette: Zen.Palette) {
        let r = stone.radius
        let body = Self.blob(center: stone.center, rx: r * 1.05, ry: r * 0.82, seed: stone.seed, roughness: 0.08)
        Self.cut(body, palette.stone, lift: 5, in: context, palette)
        // A lighter sheet on the lit side, then a piece of moss: three layers of paper.
        let light = Self.blob(center: CGPoint(x: stone.center.x - r * 0.18, y: stone.center.y - r * 0.16),
                         rx: r * 0.72, ry: r * 0.52, seed: stone.seed + 3, roughness: 0.1)
        Self.cut(light, palette.stoneLight, lift: 1.5, in: context, palette)
        let moss = Self.blob(center: CGPoint(x: stone.center.x - r * 0.3, y: stone.center.y - r * 0.38),
                        rx: r * 0.42, ry: r * 0.22, seed: stone.seed + 5, roughness: 0.18)
        Self.cut(moss, palette.moss, lift: 1.5, in: context, palette)
    }

    private func drawLeaves(in context: GraphicsContext, size: CGSize, stones: [Placed], palette: Zen.Palette) {
        let total = 36
        let count = Int((disorder * Double(total)).rounded())
        guard count > 0 else { return }
        var numbers = SeededNumbers(seed: 7)
        for index in 0..<total {
            let x = numbers.next() * size.width, y = numbers.next() * size.height
            let angle = numbers.next() * 2 * .pi, length = 10 + numbers.next() * 8, tone = numbers.next()
            guard index < count, !stones.contains(where: { hypot(x - $0.center.x, y - $0.center.y) < $0.radius * 1.1 }) else { continue }
            var leaf = context
            leaf.translateBy(x: x, y: y)
            leaf.rotate(by: .radians(angle))
            let color = tone < 0.45 ? palette.leaf : tone < 0.8 ? palette.leafDark : palette.leafPale
            Self.cut(Self.mapleLeaf(size: length), color, lift: 1.8, in: leaf, palette)
        }
    }
}

extension ZenGarden {
    /// A five-lobed maple leaf cut from card, centered on the origin, `size` across.
    /// Each lobe is broad with a point, and a short stem leaves from the bottom.
    static func mapleLeaf(size: Double) -> Path {
        let r = size / 2
        // Top, upper right, lower right, lower left, upper left.
        let lobes: [(angle: Double, length: Double)] = [(-90, 1), (-22, 0.86), (42, 0.6), (138, 0.6), (202, 0.86)]
        var path = Path()
        func point(_ degrees: Double, _ length: Double) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: cos(a) * r * length, y: sin(a) * r * length + r * 0.1)
        }
        for (index, lobe) in lobes.enumerated() {
            let next = lobes[(index + 1) % lobes.count]
            var gap = (lobe.angle + next.angle) / 2
            if index == lobes.count - 1 { gap = (lobe.angle + next.angle + 360) / 2 }
            let points = [point(lobe.angle - 16, lobe.length * 0.62), point(lobe.angle, lobe.length), point(lobe.angle + 16, lobe.length * 0.62)]
            if index == 0 { path.move(to: points[0]) } else { path.addLine(to: points[0]) }
            path.addLine(to: points[1])
            path.addLine(to: points[2])
            // The bottom gap holds the stem; the others are notches between lobes.
            if index == 2 {
                path.addLine(to: point(84, 0.22))
                path.addLine(to: point(90, 0.62))
                path.addLine(to: point(96, 0.22))
            } else {
                path.addLine(to: point(gap, 0.4))
            }
        }
        path.closeSubpath()
        return path
    }

    /// A maple leaning in from the top left: a bark branch and a crown of cut-paper
    /// clusters in three reds, with leaves pinned on the front layer.
    fileprivate func drawMaple(in context: GraphicsContext, size: CGSize, palette: Zen.Palette) {
        let h = size.height
        var branch = Path()
        branch.move(to: CGPoint(x: -10, y: h * 0.30))
        branch.addQuadCurve(to: CGPoint(x: size.width * 0.30, y: h * 0.10), control: CGPoint(x: size.width * 0.12, y: h * 0.30))
        branch.addLine(to: CGPoint(x: size.width * 0.30, y: h * 0.13))
        branch.addQuadCurve(to: CGPoint(x: -10, y: h * 0.40), control: CGPoint(x: size.width * 0.12, y: h * 0.36))
        branch.closeSubpath()
        Self.cut(branch, palette.bark, lift: 4, in: context, palette)

        let clusters: [(x: Double, y: Double, r: Double)] = [
            (0.02, 0.02, 0.26), (0.13, 0.0, 0.22), (0.24, 0.04, 0.17), (0.31, 0.10, 0.12), (0.06, 0.18, 0.15),
        ]
        for (layer, tone) in palette.crown.enumerated() {
            for (index, cluster) in clusters.enumerated() {
                let shrink = 1 - Double(layer) * 0.22
                let center = CGPoint(x: cluster.x * size.width + Double(layer) * h * 0.012,
                                     y: cluster.y * h + Double(layer) * h * 0.01)
                let shape = Self.blob(center: center, rx: cluster.r * h * 1.15 * shrink, ry: cluster.r * h * shrink,
                                 seed: Double(index) * 1.9 + Double(layer), roughness: 0.16)
                Self.cut(shape, tone, lift: 3 - Double(layer) * 0.6, in: context, palette)
            }
        }
        // Leaves pinned on the crown: the countable motif that makes it read as a tree.
        var numbers = SeededNumbers(seed: 31)
        for _ in 0..<22 {
            let cluster = clusters[Int(numbers.next() * Double(clusters.count))]
            let angle = numbers.next() * 2 * .pi, distance = numbers.next() * cluster.r * h * 0.8
            var leaf = context
            leaf.translateBy(x: cluster.x * size.width + cos(angle) * distance * 1.15, y: cluster.y * h + sin(angle) * distance)
            leaf.rotate(by: .radians(numbers.next() * 1.2 - 0.6))
            let tone = numbers.next()
            Self.cut(Self.mapleLeaf(size: h * (0.07 + tone * 0.03)), tone < 0.5 ? palette.leafPale : palette.leaf, lift: 1.5, in: leaf, palette)
        }
    }
}

/// The garden's maple alone, to lay over leaves that lie on the garden.
struct MapleCanopy: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            ZenGarden(disorder: 0).drawMaple(in: context, size: size, palette: Zen.Palette(scheme))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension ZenGarden.Stone {
    /// The arrangement used across the app: a large stone, a small one near it, and one apart.
    static let trio = [
        ZenGarden.Stone(x: 0.72, y: 0.5, size: 0.16),
        ZenGarden.Stone(x: 0.79, y: 0.74, size: 0.07),
        ZenGarden.Stone(x: 0.26, y: 0.66, size: 0.1),
    ]
}

/// Repeatable numbers in 0..<1, so the leaves fall in the same places every time.
struct SeededNumbers {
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
        /// Paper sheets of the raked sand, from the back to the front.
        let bands: [Color]
        /// Rings around the stones, from the inner one out.
        let pools: [Color]
        let ink, lip, shadow, stone, stoneLight, moss, leaf, leafDark, leafPale, bark, wicker: Color
        /// The window around the garden: the page, and the darker sidebar beside it.
        let page, sidebar: Color
        /// The maple's crown, from the back layer to the front.
        let crown: [Color]

        init(_ scheme: ColorScheme) {
            func tone(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
            if scheme == .dark {
                // Dusk: deep teal sand, so the warm maple is the one bright thing.
                bands = [tone(0.10, 0.16, 0.18), tone(0.14, 0.21, 0.23), tone(0.09, 0.14, 0.16), tone(0.12, 0.19, 0.21)]
                pools = [tone(0.20, 0.28, 0.29), tone(0.17, 0.25, 0.26), tone(0.14, 0.21, 0.23)]
                ink = Color(red: 0.01, green: 0.03, blue: 0.05).opacity(0.8)
                lip = .white.opacity(0.12)
                // Shadows take the world's color: navy at dusk, never grey.
                shadow = Color(red: 0.01, green: 0.04, blue: 0.08).opacity(0.8)
                stone = tone(0.36, 0.34, 0.32)
                stoneLight = tone(0.50, 0.47, 0.43)
                moss = tone(0.45, 0.60, 0.33)
                leaf = tone(0.92, 0.32, 0.20)
                leafDark = tone(0.98, 0.56, 0.20)
                leafPale = tone(0.98, 0.78, 0.32)
                bark = tone(0.22, 0.14, 0.11)
                wicker = tone(0.62, 0.46, 0.30)
                page = tone(0.10, 0.15, 0.17)
                sidebar = tone(0.075, 0.115, 0.13)
                crown = [tone(0.50, 0.10, 0.12), tone(0.76, 0.18, 0.15), tone(0.93, 0.40, 0.18)]
            } else {
                bands = [tone(0.90, 0.86, 0.78), tone(0.95, 0.92, 0.85), tone(0.87, 0.82, 0.73), tone(0.93, 0.89, 0.81)]
                pools = [tone(0.98, 0.96, 0.92), tone(0.95, 0.92, 0.86), tone(0.92, 0.88, 0.81)]
                ink = Color(red: 0.36, green: 0.25, blue: 0.16).opacity(0.55)
                lip = Color(red: 1, green: 0.98, blue: 0.93).opacity(0.8)
                // Shadows take the world's color: warm amber on sand, never grey.
                shadow = Color(red: 0.45, green: 0.30, blue: 0.15).opacity(0.35)
                stone = tone(0.40, 0.41, 0.42)
                stoneLight = tone(0.56, 0.57, 0.56)
                moss = tone(0.42, 0.56, 0.30)
                leaf = tone(0.84, 0.24, 0.16)
                leafDark = tone(0.93, 0.50, 0.16)
                leafPale = tone(0.95, 0.72, 0.26)
                bark = tone(0.36, 0.24, 0.18)
                wicker = tone(0.76, 0.60, 0.40)
                page = tone(0.96, 0.94, 0.89)
                sidebar = tone(0.91, 0.88, 0.81)
                crown = [tone(0.58, 0.12, 0.12), tone(0.80, 0.22, 0.15), tone(0.94, 0.45, 0.18)]
            }
        }
    }

    /// How untidy the garden looks for an amount that can be cleaned: 50 GB and more is the most.
    static func disorder(for bytes: Int64) -> Double {
        min(1, max(0, Double(bytes) / 50_000_000_000)).squareRoot()
    }
}
