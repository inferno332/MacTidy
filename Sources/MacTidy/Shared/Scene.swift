// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// One thing a scene draws and can name: a fish, a plant, a lantern.
struct SceneSprite: Identifiable {
    let id: String
    let title: String
    var detail = ""
    let slot: SceneSlots.Slot
    /// What the scene needs to draw it: speed, whether it is lit, how far it has grown.
    var value = 0.0
}

/// A band across the top of a page showing its corner of the garden. The page
/// lays out its sprites for the band's size and draws them; the band adds the
/// paper ground, a label for the sprite under the pointer, and clicks.
/// With `fps` it redraws that often, otherwise only when its data changes.
struct SceneBand: View {
    let page: Page
    var height: CGFloat = 170
    var fps: Double?
    let layout: (CGSize) -> [SceneSprite]
    var tap: ((SceneSprite.ID) -> Void)?
    let draw: (GraphicsContext, CGSize, Zen.Palette, [SceneSprite], SceneSprite.ID?, Double) -> Void

    @State private var hovered: SceneSprite.ID?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState

    var body: some View {
        GeometryReader { proxy in
            let sprites = layout(proxy.size)
            let palette = Zen.Palette(scheme), tones = page.ground(scheme)
            ZStack(alignment: .topLeading) {
                if let fps, !reduceMotion {
                    // Still while the window is in the back, so a scene costs nothing unseen.
                    TimelineView(.animation(minimumInterval: 1 / fps, paused: activeState == .inactive)) { timeline in
                        canvas(sprites, palette, tones, time: timeline.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    canvas(sprites, palette, tones, time: 0)
                }
                if let sprite = sprites.first(where: { $0.id == hovered }), !sprite.title.isEmpty {
                    PaperLabel(title: sprite.title, detail: sprite.detail)
                        .position(x: min(max(sprite.slot.x, 90), proxy.size.width - 90),
                                  y: max(26, sprite.slot.y - sprite.slot.radius - 30))
                        .transition(reduceMotion ? .opacity : .offset(y: 8).combined(with: .opacity))
                        .id(sprite.id)
                        .allowsHitTesting(false)
                }
            }
            .animation(.paper, value: hovered)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): hovered = hit(point, in: sprites)?.id
                case .ended: hovered = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { point in
                if let tap, let sprite = hit(point, in: sprites) { tap(sprite.id) }
            }
        }
        .frame(height: height)
        .clipped()
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityHidden(true)
    }

    private func canvas(_ sprites: [SceneSprite], _ palette: Zen.Palette, _ tones: [Color], time: Double) -> some View {
        Canvas { context, size in
            SceneArt.ground(in: context, size: size, tones: tones, palette: palette)
            draw(context, size, palette, sprites, hovered, time)
        }
    }

    private func hit(_ point: CGPoint, in sprites: [SceneSprite]) -> SceneSprite? {
        sprites
            .filter { hypot($0.slot.x - point.x, $0.slot.y - point.y) < max($0.slot.radius * 1.3, 16) }
            .min { hypot($0.slot.x - point.x, $0.slot.y - point.y) < hypot($1.slot.x - point.x, $1.slot.y - point.y) }
    }
}

/// A small card of paper naming what the pointer is over.
struct PaperLabel: View {
    let title: String
    var detail = ""

    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.callout.weight(.semibold)).lineLimit(1)
            if !detail.isEmpty { Text(detail).font(.callout).monospacedDigit().foregroundStyle(.secondary).lineLimit(1) }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.background, in: .rect(cornerRadius: 8, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
        .fixedSize()
    }
}

/// Paper pieces shared by the scenes.
@MainActor enum SceneArt {
    /// Sheets of paper in `tones`, back to front, each with a gently waving top edge.
    static func ground(in context: GraphicsContext, size: CGSize, tones: [Color], palette: Zen.Palette) {
        guard let back = tones.first else { return }
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(back))
        let count = tones.count
        for index in 1..<max(count, 1) {
            let top = size.height * (0.15 + 0.85 * Double(index) / Double(count))
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            var x = 0.0
            while x <= size.width + 8 {
                path.addLine(to: CGPoint(x: x, y: top + sin(x / size.width * .pi * 3 + Double(index)) * size.height * 0.03))
                x += 8
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
            ZenGarden.cut(path, tones[index], lift: 2, in: context, palette)
        }
    }

    /// A cut piece with a flat offset shadow instead of a blurred one, cheap enough to redraw every frame.
    static func flat(_ shape: Path, _ color: Color, in context: GraphicsContext, _ palette: Zen.Palette, lift: Double = 2) {
        var shadow = context
        shadow.translateBy(x: lift * 0.7, y: lift)
        shadow.fill(shape, with: .color(palette.shadow.opacity(0.6)))
        context.fill(shape, with: .color(color))
        context.stroke(shape, with: .color(palette.ink), lineWidth: 0.7)
    }

    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    /// A stable number for a name, to vary sprites without changing between launches.
    static func seed(_ text: String) -> Double {
        Double(text.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value } % 1000) / 1000
    }
}

extension Page {
    /// The page itself, in the color of its corner of the garden.
    func paper(_ scheme: ColorScheme) -> Color {
        let dark = scheme == .dark
        let (r, g, b): (Double, Double, Double) = switch self {
        case .status: dark ? (0.08, 0.11, 0.19) : (0.94, 0.95, 0.98)
        case .clean: dark ? (0.10, 0.15, 0.17) : (0.96, 0.94, 0.89)
        case .apps: dark ? (0.14, 0.11, 0.09) : (0.97, 0.94, 0.89)
        case .disk: dark ? (0.11, 0.13, 0.08) : (0.96, 0.96, 0.89)
        case .history: dark ? (0.13, 0.12, 0.09) : (0.97, 0.95, 0.89)
        case .processes: dark ? (0.06, 0.12, 0.17) : (0.93, 0.96, 0.97)
        case .startup: dark ? (0.15, 0.09, 0.14) : (0.98, 0.94, 0.93)
        case .updates: dark ? (0.08, 0.14, 0.10) : (0.94, 0.97, 0.93)
        case .maintenance: dark ? (0.11, 0.11, 0.12) : (0.95, 0.95, 0.94)
        case .tools: dark ? (0.14, 0.10, 0.07) : (0.97, 0.94, 0.90)
        }
        return Color(red: r, green: g, blue: b)
    }

    /// The paper sheets of the page's scene, from the back to the front.
    func ground(_ scheme: ColorScheme) -> [Color] {
        let dark = scheme == .dark
        let tones: [(Double, Double, Double)] = switch self {
        case .status: dark ? [(0.10, 0.14, 0.26), (0.13, 0.18, 0.30), (0.12, 0.22, 0.20), (0.10, 0.18, 0.16)]
            : [(0.78, 0.87, 0.95), (0.86, 0.92, 0.97), (0.66, 0.80, 0.58), (0.58, 0.74, 0.50)]
        case .processes: dark ? [(0.05, 0.15, 0.22), (0.07, 0.19, 0.27), (0.05, 0.16, 0.23), (0.07, 0.20, 0.28)]
            : [(0.70, 0.86, 0.90), (0.62, 0.81, 0.87), (0.70, 0.86, 0.90), (0.60, 0.79, 0.86)]
        case .apps: dark ? [(0.16, 0.12, 0.09), (0.24, 0.17, 0.12), (0.20, 0.14, 0.10), (0.26, 0.18, 0.12)]
            : [(0.90, 0.85, 0.76), (0.62, 0.45, 0.32), (0.55, 0.39, 0.27), (0.62, 0.45, 0.32)]
        case .disk: dark ? [(0.12, 0.16, 0.12), (0.18, 0.24, 0.13), (0.22, 0.28, 0.14), (0.26, 0.31, 0.15)]
            : [(0.88, 0.92, 0.84), (0.66, 0.78, 0.46), (0.74, 0.82, 0.46), (0.82, 0.80, 0.46)]
        case .startup: dark ? [(0.20, 0.11, 0.20), (0.34, 0.17, 0.24), (0.18, 0.12, 0.18), (0.13, 0.09, 0.13)]
            : [(0.99, 0.86, 0.78), (0.98, 0.76, 0.66), (0.78, 0.58, 0.62), (0.62, 0.46, 0.52)]
        case .updates: dark ? [(0.09, 0.16, 0.12), (0.12, 0.21, 0.14), (0.16, 0.26, 0.15), (0.20, 0.15, 0.11)]
            : [(0.92, 0.96, 0.90), (0.80, 0.90, 0.72), (0.70, 0.84, 0.58), (0.66, 0.50, 0.36)]
        case .history: dark ? [(0.15, 0.13, 0.09), (0.22, 0.19, 0.12), (0.30, 0.25, 0.15), (0.20, 0.16, 0.11)]
            : [(0.94, 0.90, 0.80), (0.86, 0.79, 0.62), (0.76, 0.66, 0.46), (0.66, 0.55, 0.38)]
        case .maintenance: dark ? [(0.12, 0.12, 0.13), (0.16, 0.16, 0.17), (0.20, 0.20, 0.21), (0.14, 0.14, 0.15)]
            : [(0.95, 0.95, 0.93), (0.88, 0.88, 0.86), (0.80, 0.80, 0.78), (0.90, 0.90, 0.88)]
        case .tools: dark ? [(0.16, 0.11, 0.08), (0.28, 0.19, 0.12), (0.34, 0.23, 0.14), (0.30, 0.20, 0.13)]
            : [(0.95, 0.91, 0.85), (0.78, 0.60, 0.42), (0.72, 0.54, 0.36), (0.66, 0.48, 0.32)]
        case .clean: dark ? [(0.10, 0.16, 0.18), (0.14, 0.21, 0.23)] : [(0.90, 0.86, 0.78), (0.95, 0.92, 0.85)]
        }
        return tones.map { Color(red: $0.0, green: $0.1, blue: $0.2) }
    }
}
