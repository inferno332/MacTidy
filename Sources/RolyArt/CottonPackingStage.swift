// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// What Roly's parcel shows in the Clean Up scene.
public enum PackingBox: Equatable, Sendable {
    /// Tied with string: nothing to do yet, or all done.
    case closed
    /// Open and empty: Roly is looking, or nothing is selected.
    case open
    /// Filled with what is selected.
    case full
}

/// The Clean Up scene. Each small object on the mat stands for one part of the scan, and the parcel
/// holds what is selected, so the picture tells the same story as the list beside it.
public struct CottonPackingStage: View {
    /// An object on the mat, in the order of the start page.
    public enum Spot: Int, CaseIterable, Sendable {
        case upperScroll, gear, lint, cards, lowerScroll

        func anchor(dark: Bool) -> UnitPoint {
            switch self {
            case .upperScroll: dark ? UnitPoint(x: 0.47, y: 0.29) : UnitPoint(x: 0.47, y: 0.21)
            case .lowerScroll: dark ? UnitPoint(x: 0.42, y: 0.41) : UnitPoint(x: 0.40, y: 0.42)
            case .cards: dark ? UnitPoint(x: 0.73, y: 0.31) : UnitPoint(x: 0.76, y: 0.23)
            case .gear: dark ? UnitPoint(x: 0.81, y: 0.60) : UnitPoint(x: 0.82, y: 0.48)
            case .lint: dark ? UnitPoint(x: 0.79, y: 0.73) : UnitPoint(x: 0.61, y: 0.36)
            }
        }
    }

    let box: PackingBox
    let boxLabel: SceneItem?
    let items: [Spot: SceneItem]
    /// The object the scan is looking at.
    let searching: Spot?
    /// While files move, a label that goes away drops into the parcel.
    let isPacking: Bool
    @Binding var highlighted: Spot?
    let onToggle: ((Spot) -> Void)?
    let boxHelp: String
    let onBox: (() -> Void)?
    /// Where the light was last, so it goes out in place.
    @State private var lastSpot = Spot.upperScroll
    @State private var wasLit = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        box: PackingBox,
        boxLabel: SceneItem? = nil,
        items: [Spot: SceneItem] = [:],
        searching: Spot? = nil,
        isPacking: Bool = false,
        highlighted: Binding<Spot?> = .constant(nil),
        onToggle: ((Spot) -> Void)? = nil,
        boxHelp: String = "",
        onBox: (() -> Void)? = nil
    ) {
        self.box = box
        self.boxLabel = boxLabel
        self.items = items
        self.searching = searching
        self.isPacking = isPacking
        self._highlighted = highlighted
        self.onToggle = onToggle
        self.boxHelp = boxHelp
        self.onBox = onBox
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let rect = CottonSeamlessBackdrop.artRect(plate: .knolling, dark: dark, in: geo.size, reservedLeftWidth: reservedLeft)
            let boxPoint = point(dark ? UnitPoint(x: 0.52, y: 0.60) : UnitPoint(x: 0.48, y: 0.66), in: rect, size: geo.size)

            ZStack {
                plates
                light(in: rect, size: geo.size)

                if let onBox {
                    Button(action: onBox) {
                        Color.clear.frame(width: rect.width * 0.26, height: rect.height * 0.3).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(boxHelp)
                    .position(boxPoint)
                    .accessibilityHidden(true)
                }
                if let boxLabel {
                    // On the front flap, so the inside of the parcel stays in view.
                    BoxLabel(item: boxLabel)
                        .position(point(dark ? UnitPoint(x: 0.50, y: 0.77) : UnitPoint(x: 0.51, y: 0.76), in: rect, size: geo.size))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .zIndex(1)
                }
                ForEach(Spot.allCases, id: \.self) { spot in
                    if let item = items[spot] {
                        let place = point(spot.anchor(dark: dark), in: rect, size: geo.size)
                        tag(item, at: spot)
                            .position(place)
                            .transition(.asymmetric(insertion: arrival, removal: departure(from: place, to: boxPoint)))
                            .zIndex(2)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.5, bounce: 0), value: items.keys.sorted { $0.rawValue < $1.rawValue })
            .animation(.easeInOut(duration: 0.2), value: boxLabel?.id)
        }
    }

    /// SwiftUI puts a view that leaves a `ZStack` below the others, where the picture would hide it. An explicit
    /// `zIndex` keeps it in front until it has gone, here and on the labels.
    ///
    /// The same drawing with the parcel in another state. The closed one stays below, so a fade never shows through.
    private var plates: some View {
        ZStack {
            CottonSeamlessBackdrop(plate: .knolling, reservedLeftWidth: reservedLeft)
            if box != .closed {
                // Open and full leave as one picture, or the empty box would show for a moment.
                ZStack {
                    CottonSeamlessBackdrop(plate: .knollingOpen, reservedLeftWidth: reservedLeft)
                    if box == .full {
                        CottonSeamlessBackdrop(plate: .knollingFull, reservedLeftWidth: reservedLeft)
                            .transition(.opacity)
                            .zIndex(1)
                    }
                }
                .compositingGroup()
                .transition(.opacity)
                .zIndex(1)
            }
        }
        // The labels land in the parcel before it is tied.
        .animation(.easeInOut(duration: 0.35).delay(box == .closed && !reduceMotion ? 0.3 : 0), value: box)
    }

    /// Lamplight on the object being searched, or on the one under the pointer. It moves only when that changes.
    private func light(in rect: CGRect, size: CGSize) -> some View {
        let spot = highlighted ?? searching
        let radius = rect.width * 0.13
        return ZStack {
            if spot != nil {
                Glow(radius: radius, isBreathing: searching != nil && highlighted == nil && !reduceMotion)
                    .transition(.opacity)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
        .animation(.easeOut(duration: 0.2), value: spot == nil)
        .position(point((spot ?? lastSpot).anchor(dark: scheme == .dark), in: rect, size: size))
        // A light that comes on starts in its place; one that is on already moves there.
        .animation(reduceMotion || !wasLit ? nil : .spring(duration: 0.5, bounce: 0), value: spot ?? lastSpot)
        .blendMode(.screen)
        .allowsHitTesting(false)
        .onChange(of: spot, initial: true) {
            if let spot { lastSpot = spot }
            wasLit = spot != nil
        }
    }

    @ViewBuilder private func tag(_ item: SceneItem, at spot: Spot) -> some View {
        let label = SceneTag(item: item, isHighlighted: highlighted == spot)
        Group {
            if let onToggle {
                Button { onToggle(spot) } label: { label }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item.selected > 0 ? .isSelected : [])
            } else {
                // The list beside it says the same.
                label.accessibilityHidden(true)
            }
        }
        .fixedSize()
        .onHover { isInside in
            if isInside { highlighted = spot } else if highlighted == spot { highlighted = nil }
        }
    }

    private var arrival: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.8))
    }

    private func departure(from place: CGPoint, to box: CGPoint) -> AnyTransition {
        guard isPacking, !reduceMotion else { return .opacity }
        // It stays readable for most of the way, then disappears inside.
        return .offset(x: box.x - place.x, y: box.y - place.y)
            .combined(with: .opacity.animation(.easeIn(duration: 0.12).delay(0.22)))
    }

    private func point(_ unit: UnitPoint, in rect: CGRect, size: CGSize) -> CGPoint {
        CGPoint(
            x: min(size.width - 60, max(reservedLeft + 60, rect.minX + rect.width * unit.x)),
            y: min(size.height - 22, max(22, rect.minY + rect.height * unit.y))
        )
    }
}

/// Warm lamplight. It breathes while a search takes long, so the scene does not look stuck.
private struct Glow: View {
    let radius: CGFloat
    let isBreathing: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let light = RadialGradient(
            colors: [
                Color(.sRGB, red: 1.0, green: 0.86, blue: 0.56, opacity: scheme == .dark ? 0.50 : 0.42),
                Color(.sRGB, red: 1.0, green: 0.74, blue: 0.38, opacity: 0.16),
                .clear,
            ],
            center: .center, startRadius: 4, endRadius: radius
        )
        if isBreathing {
            light.phaseAnimator([1.0, 0.45]) { glow, strength in
                glow.opacity(strength)
            } animation: { _ in .easeInOut(duration: 1.3) }
        } else {
            light
        }
    }
}

private let tagInk = Color(.sRGB, red: 0.11, green: 0.10, blue: 0.08, opacity: 1)
private let tagPaper = Color(.sRGB, red: 0.98, green: 0.96, blue: 0.92, opacity: 0.96)

/// A label on an object: dark until it is selected, then paper with a tick.
struct SceneTag: View {
    let item: SceneItem
    let isHighlighted: Bool
    /// The colour that the same thing has in the page.
    var dot: Color?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isOn = item.selected > 0
        HStack(spacing: 5) {
            if let dot { Circle().fill(dot).frame(width: 7, height: 7) }
            if isOn {
                Image(systemName: item.selected < 1 ? "minus" : "checkmark")
                    .font(.system(size: 10, weight: .black))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                // A long name would cover the objects beside it.
                Text(item.title.count > 20 ? item.title.prefix(18) + "…" : item.title)
                    .font(.system(size: 10, weight: .semibold)).opacity(0.95)
                if !item.detail.isEmpty {
                    Text(item.detail).font(.system(size: 11, weight: .bold, design: .monospaced)).monospacedDigit()
                }
            }
            .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(isOn ? tagInk : .white)
        .background(isOn ? tagPaper : .black.opacity(isHighlighted ? 0.86 : 0.74), in: .rect(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color(.sRGB, red: 1, green: 0.82, blue: 0.48, opacity: isHighlighted ? 0.95 : 0), lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.26), radius: 5, y: 2)
        .scaleEffect(isHighlighted && !reduceMotion ? 1.05 : 1)
        .animation(.snappy(duration: 0.15), value: isHighlighted)
        .contentShape(.rect)
    }
}

/// The paper label on the parcel, with the total inside.
private struct BoxLabel: View {
    let item: SceneItem
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 1) {
            Text(item.detail)
                .font(.system(size: 17, weight: .heavy))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: item.detail)
            Text(item.title).font(.system(size: 10.5, weight: .semibold)).opacity(0.75)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .foregroundStyle(tagInk)
        .background(tagPaper, in: .rect(cornerRadius: 4, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 5, y: 2)
        // Two words fading over each other cannot be read.
        .transaction(value: item.title) { $0.animation = nil }
        .accessibilityElement(children: .combine)
    }
}
