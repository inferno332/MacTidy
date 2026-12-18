// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// One group of items, shown as a pile of leaves.
struct GardenPile: Identifiable, Equatable {
    let id: String
    let title: String
    let size: Int64
    let state: GroupSelection
}

/// The Clean Up garden with results. Each group of items is a pile of leaves,
/// larger for more bytes; clicking a pile selects the whole group. When items
/// move to the Trash a rake sweeps across and their piles fly into the basket.
struct GardenField<Header: View>: View {
    let piles: [GardenPile]
    let disorder: Double
    /// Goes up by one each time items were moved, which starts a sweep.
    let sweeps: Int
    let toggle: (GardenPile.ID) -> Void
    @ViewBuilder let header: Header

    @State private var hovered: GardenPile.ID?
    /// Where the rake is while it sweeps.
    @State private var rake: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            let placed = zip(piles, LeafPiles.layout(sizes: piles.map(\.size), width: width, height: height)).map { PlacedPile(pile: $0, spot: $1) }
            let basket = CGPoint(x: width * 0.92, y: height * 0.78)
            ZStack(alignment: .topLeading) {
                ZenGarden(disorder: disorder, stones: [.init(x: 0.93, y: 0.3, size: 0.11)], showsMaple: false, showsLeaves: false)
                    .animation(.easeInOut(duration: 1.4), value: disorder)
                LeafCarpet(count: Int(disorder * 260), stones: [.init(x: 0.93, y: 0.3, size: 0.11)])
                Basket().frame(width: 70, height: 54).position(basket)
                ForEach(placed) { item in
                    pileButton(item.pile, radius: item.spot.radius)
                        .position(x: item.spot.x, y: item.spot.y)
                        .transition(flight(from: item.spot, to: basket, width: width))
                }
                if let item = placed.first(where: { $0.id == hovered }) {
                    label(item.pile).position(x: item.spot.x, y: max(30, item.spot.y - item.spot.radius * 0.75 - 28))
                        .allowsHitTesting(false)
                        .transition(reduceMotion ? .opacity : .offset(y: 8).combined(with: .opacity))
                        .id(item.id)
                }
                FallingLeaves(isPaused: hovered != nil, count: 4)
                if let rake {
                    Rake().frame(width: 120, height: height).position(x: rake, y: height / 2).allowsHitTesting(false)
                }
                header
                    .padding(16)
                    .background(.background, in: .rect(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
                    .padding(14)
            }
            .animation(.easeIn(duration: 0.6), value: piles)
            .animation(.paper, value: hovered)
            .onChange(of: sweeps) { sweep(across: width) }
        }
    }

    private func pileButton(_ pile: GardenPile, radius: Double) -> some View {
        Button { toggle(pile.id) } label: {
            LeafPile(seed: pile.title, radius: radius, rustle: hovered == pile.id && !reduceMotion ? 1 : 0)
                // Leaves overshoot and settle, which reads as a rustle.
                .animation(.spring(response: 0.35, dampingFraction: 0.4), value: hovered == pile.id)
                .offset(y: pile.state == .all ? -7 : hovered == pile.id ? -3 : 0)
                .shadow(color: .black.opacity(pile.state == .all ? 0.3 : 0), radius: 8, y: 6)
                .overlay(alignment: .topTrailing) {
                    if pile.state != .none {
                        Image(systemName: pile.state == .all ? "checkmark.circle.fill" : "minus.circle.fill")
                            .font(.title2).foregroundStyle(.white, Color.brand)
                            .offset(x: -radius * 0.25, y: radius * 0.15)
                    }
                }
                .contentShape(Ellipse())
        }
        .buttonStyle(.plain)
        .animation(.paper, value: pile.state)
        .animation(.paper, value: hovered)
        .onHover { inside in
            if inside { hovered = pile.id } else if hovered == pile.id { hovered = nil }
        }
        .accessibilityLabel("\(pile.title), \(bytes(pile.size))")
        .accessibilityValue(pile.state == .all ? String(localized: "Selected") : pile.state == .some ? String(localized: "Partly selected") : String(localized: "Not selected"))
    }

    private func label(_ pile: GardenPile) -> some View {
        VStack(spacing: 2) {
            Text(pile.title).font(.callout.weight(.semibold))
            Text(bytes(pile.size)).font(.callout).monospacedDigit().foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.background, in: .rect(cornerRadius: 8, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
        .fixedSize()
    }

    /// A moved pile flies into the basket once the rake reaches it.
    private func flight(from spot: LeafPiles.Pile, to basket: CGPoint, width: Double) -> AnyTransition {
        guard !reduceMotion else { return .identity }
        let away = FlyAway(dx: basket.x - spot.x, dy: basket.y - spot.y, isGone: true)
        let here = FlyAway(dx: basket.x - spot.x, dy: basket.y - spot.y, isGone: false)
        return .asymmetric(insertion: .identity,
                           removal: .modifier(active: away, identity: here).animation(.easeIn(duration: 0.5).delay(spot.x / width * 0.9)))
    }

    private func sweep(across width: Double) {
        guard !reduceMotion else { return }
        Task {
            rake = -60
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.easeInOut(duration: 1.2)) { rake = width + 60 }
            try? await Task.sleep(for: .seconds(1.3))
            rake = nil
        }
    }
}

/// A pile and where it lies.
private struct PlacedPile: Identifiable {
    let pile: GardenPile
    let spot: LeafPiles.Pile
    var id: String { pile.id }
}

private struct FlyAway: ViewModifier {
    let dx: Double, dy: Double
    let isGone: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(isGone ? 0.15 : 1)
            .rotationEffect(.degrees(isGone ? 160 : 0))
            .offset(x: isGone ? dx : 0, y: isGone ? dy : 0)
    }
}

/// A mound of cut-paper maple leaves, the same arrangement for the same seed.
private struct LeafPile: View, Animatable {
    let seed: String
    let radius: Double
    /// 0 at rest; 1 when the pointer stirs the top leaves.
    var rustle: Double

    nonisolated var animatableData: Double {
        get { rustle }
        set { rustle = newValue }
    }
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let palette = Zen.Palette(scheme)
            let center = CGPoint(x: size.width / 2, y: size.height * 0.66)
            let number = UInt64(seed.unicodeScalars.reduce(0) { $0 &* 31 &+ UInt32($1.value) })
            var numbers = SeededNumbers(seed: number)
            let mound = ZenGarden.blob(center: center, rx: radius * 0.8, ry: radius * 0.36, seed: Double(number % 13), roughness: 0.1)
            ZenGarden.cut(mound, palette.crown[0], lift: 4, in: context, palette)
            let count = Int(14 + radius * 1.1)
            let leaves = (0..<count).map { _ in
                (spread: numbers.next().squareRoot(), angle: numbers.next() * 2 * .pi, turn: numbers.next() * 2 * .pi,
                 size: numbers.next(), tone: numbers.next())
            }
            // The outer leaves first, so the top of the mound lies over them.
            for leaf in leaves.sorted(by: { $0.spread > $1.spread }) {
                var layer = context
                // A dome: leaves near the middle sit higher.
                layer.translateBy(x: center.x + cos(leaf.angle) * leaf.spread * radius * 0.85,
                                  y: center.y + sin(leaf.angle) * leaf.spread * radius * 0.32 - (1 - leaf.spread * leaf.spread) * radius * 0.42)
                // The top leaves lift and turn under the pointer; the bottom ones stay put.
                let stir = rustle * max(0, 1 - leaf.spread * 1.6)
                layer.translateBy(x: 0, y: -stir * radius * 0.12)
                layer.rotate(by: .radians(leaf.turn + stir * (leaf.size - 0.5) * 1.4))
                let length = min(28, max(12, radius * (0.3 + leaf.size * 0.18)))
                let color = leaf.tone < 0.45 ? palette.leaf : leaf.tone < 0.8 ? palette.leafDark : palette.leafPale
                ZenGarden.cut(ZenGarden.mapleLeaf(size: length), color, lift: 1.5, in: layer, palette)
            }
        }
        .frame(width: radius * 2.1, height: radius * 1.3)
        .accessibilityHidden(true)
    }
}

/// A woven paper basket: where swept leaves go, as moved items go to the Trash.
private struct Basket: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let palette = Zen.Palette(scheme)
            let w = size.width, h = size.height
            var bowl = Path()
            bowl.move(to: CGPoint(x: w * 0.04, y: h * 0.28))
            bowl.addLine(to: CGPoint(x: w * 0.96, y: h * 0.28))
            bowl.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.98), control: CGPoint(x: w * 0.92, y: h * 1.02))
            bowl.addQuadCurve(to: CGPoint(x: w * 0.04, y: h * 0.28), control: CGPoint(x: w * 0.08, y: h * 1.02))
            ZenGarden.cut(Path(ellipseIn: CGRect(x: 0, y: h * 0.14, width: w, height: h * 0.28)), palette.bark, lift: 3, in: context, palette)
            ZenGarden.cut(bowl, palette.wicker, lift: 4, in: context, palette)
            for band in [0.48, 0.68] {
                let strip = Path(roundedRect: CGRect(x: w * 0.1 + band * 4, y: h * band, width: w * 0.8 - band * 8, height: h * 0.09), cornerRadius: 2)
                ZenGarden.cut(strip, palette.bark, lift: 1, in: context, palette)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A paper rake: a head of teeth across the garden and a handle leaning back.
private struct Rake: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let palette = Zen.Palette(scheme)
            let x = size.width * 0.62, top = size.height * 0.12, bottom = size.height * 0.88
            var handle = Path()
            handle.move(to: CGPoint(x: x - 3, y: size.height * 0.5))
            handle.addLine(to: CGPoint(x: 0, y: -10))
            handle.addLine(to: CGPoint(x: 8, y: -10))
            handle.addLine(to: CGPoint(x: x + 3, y: size.height * 0.5))
            handle.closeSubpath()
            ZenGarden.cut(handle, palette.bark, lift: 6, in: context, palette)
            for y in stride(from: top + 6, to: bottom, by: 13) {
                let tooth = Path(roundedRect: CGRect(x: x + 3, y: y - 2, width: 13, height: 4), cornerRadius: 2)
                ZenGarden.cut(tooth, palette.wicker, lift: 2, in: context, palette)
            }
            let head = Path(roundedRect: CGRect(x: x - 5, y: top, width: 10, height: bottom - top), cornerRadius: 4)
            ZenGarden.cut(head, palette.bark, lift: 6, in: context, palette)
        }
        .accessibilityHidden(true)
    }
}
