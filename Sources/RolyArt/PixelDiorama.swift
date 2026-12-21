// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

// MARK: - Asset Identifiers

/// The five 16-bit architectural room backdrops that host Roly's interactive dioramas.
public enum DioramaRoom: String, CaseIterable, Sendable {
    case office
    case workshop
    case station
    case warehouse
    case control
}

/// Supporting cast and clutter critters layered into interactive scenes.
public enum CastMember: String, CaseIterable, Sendable {
    case halIdle = "cast-hal-idle"
    case halWaving = "cast-hal-waving"
    case ottilieIdle = "cast-ottilie-idle"
    case ottilieSearching = "cast-ottilie-searching"
    case voltCalm = "cast-volt-calm"
    case voltAlarmed = "cast-volt-alarmed"
    case critterFuzz = "critter-fuzz"
    case critterScrap = "critter-scrap"
    case critterCrumb = "critter-crumb"
}

/// Interactive 16-bit pixel props driven by live system metrics and scan models.
public enum DioramaProp: String, CaseIterable, Sendable {
    case macMachine = "prop-mac-machine"
    case crateRam = "prop-crate-ram"
    case cabinetClosed = "prop-cabinet-closed"
    case cabinetOverflow = "prop-cabinet-overflow"
    case heapLint = "prop-heap-lint"
    case binClosed = "prop-bin-closed"
    case binOpen = "prop-bin-open"
    case suitcaseCobalt = "prop-suitcase-cobalt"
    case suitcaseCoral = "prop-suitcase-coral"
    case parcelTaped = "prop-parcel-taped"
    case flagTerracotta = "prop-flag-terracotta"
    case warehouseCrate = "prop-warehouse-crate"
    case fileJar = "prop-file-jar"
    case boilerCool = "prop-boiler-cool"
    case boilerHot = "prop-boiler-hot"
}

// MARK: - Pure Testable Diorama Layout Math

/// Pure geometry and data-projection helpers for layered 16-bit dioramas.
public enum DioramaLayout {
    /// Maps real memory usage `0...100` to `1...5` stacked wooden crates.
    public static func crateStackCount(memoryPercent: Double) -> Int {
        guard memoryPercent.isFinite else { return 1 }
        let clamped = min(max(memoryPercent, 0), 100)
        return max(1, min(5, Int((clamped / 20.0).rounded(.up))))
    }

    /// Progressive lean (in degrees) for the upper memory crates as pressure climbs.
    public static func crateLeanDegrees(memoryPercent: Double, isTight: Bool) -> Double {
        guard memoryPercent.isFinite else { return 0 }
        let excess = max(0, min(100, memoryPercent) - 60) / 40.0
        return excess * (isTight ? 7.5 : 2.5)
    }

    /// Evenly distributes `count` floor slots across `[minX, maxX]`.
    public static func slots(count: Int, minX: CGFloat, maxX: CGFloat) -> [CGFloat] {
        guard count > 0, maxX > minX else { return [] }
        let step = (maxX - minX) / CGFloat(count)
        return (0..<count).map { minX + step * (CGFloat($0) + 0.5) }
    }

    /// Returns the index of the closest slot center within `halfWidth`, or `nil`.
    public static func hitIndex(at x: CGFloat, centers: [CGFloat], halfWidth: CGFloat) -> Int? {
        guard halfWidth > 0 else { return nil }
        var best: (idx: Int, dist: CGFloat)?
        for (idx, cx) in centers.enumerated() {
            let d = abs(x - cx)
            if d <= halfWidth, best == nil || d < best!.dist {
                best = (idx, d)
            }
        }
        return best?.idx
    }

    /// Maps normalized CPU fraction (`0...1`) to a boiler gauge needle angle (`-130°...+130°`).
    public static func boilerNeedleDegrees(cpuFraction: Double) -> Double {
        let clamped = min(max(cpuFraction.isFinite ? cpuFraction : 0, 0), 1)
        return -130.0 + clamped * 260.0
    }

    /// Shared geometry for the Overview Office backdrop and its interactive props so props always
    /// stand strictly inside the wooden workshop floor to the right of the hand-torn paper edge.
    public struct OfficeGeometry: Equatable, Sendable {
        public let drawX: CGFloat
        public let drawY: CGFloat
        public let drawW: CGFloat
        public let drawH: CGFloat
        public let tearEdgeX: CGFloat
        public let floorLeftX: CGFloat
        public let floorY: CGFloat
        public let propScale: CGFloat
    }

    /// Computes unified placement for `room-office` and its interactive floor props across any
    /// window width (`Overview` hero or compact `ArtSheet` preview).
    public static func officeGeometry(
        width: CGFloat,
        height: CGFloat,
        reserve: CGFloat,
        tearX: CGFloat = 0.3311,
        imageAspect: CGFloat = 447.0 / 251.0
    ) -> OfficeGeometry {
        let W = max(1, width)
        let H = max(1, height)
        let drawH = H * 1.12
        let natW = drawH * imageAspect
        let neededW = max(natW, (W - reserve) / max(0.25, 1.0 - tearX))
        // Keep horizontal aspect gentle (<= 1.22x) so the 4-pane window and wall fan stay crisp.
        let drawW = min(neededW, natW * 1.22)
        let drawX = max(reserve - tearX * drawW, W - drawW)
        let drawY = -(drawH - H) * 0.72
        let tearEdgeX = drawX + tearX * drawW
        let floorLeftX = drawX + (tearX + 0.036) * drawW
        let floorY = drawY + drawH * 0.875
        let propScale = min(1.0, max(0.45, H / 268.0))
        return OfficeGeometry(
            drawX: drawX,
            drawY: drawY,
            drawW: drawW,
            drawH: drawH,
            tearEdgeX: tearEdgeX,
            floorLeftX: floorLeftX,
            floorY: floorY,
            propScale: propScale
        )
    }

    /// Shared geometry for the Departure Station backdrop (`room-station`), keeping the arched
    /// waiting hall tiled cleanly leftward while anchoring the raised stone platform on the right.
    public struct StationGeometry: Equatable, Sendable {
        public let drawY: CGFloat
        public let drawH: CGFloat
        public let mainOriginX: CGFloat
        public let mainW: CGFloat
        public let bayW: CGFloat
        public let platformStepX: CGFloat
        public let floorY: CGFloat
        public let platformY: CGFloat
    }

    /// Computes unified placement for `room-station` waiting floor, raised departure platform,
    /// and repeating arched-window bays so luggage and Hal align with the exact pixel stairs.
    public static func stationGeometry(
        width: CGFloat,
        height: CGFloat,
        imageAspect: CGFloat = 447.0 / 251.0
    ) -> StationGeometry {
        let W = max(1, width)
        let H = max(1, height)
        let drawH = H * 1.12
        let drawY = -(drawH - H) * 0.50
        let mainW = drawH * imageAspect
        let mainOriginX = max(0, W - mainW)
        let bayW = mainW * 0.59
        let platformStepX = mainOriginX + mainW * 0.605
        let floorY = drawY + drawH * 0.825
        let platformY = drawY + drawH * 0.755
        return StationGeometry(
            drawY: drawY,
            drawH: drawH,
            mainOriginX: mainOriginX,
            mainW: mainW,
            bayW: bayW,
            platformStepX: platformStepX,
            floorY: floorY,
            platformY: platformY
        )
    }

    /// Clamps a centered tooltip/tag `x` coordinate safely inside `[padding, width - padding]`.
    public static func clampedTagX(_ x: CGFloat, tagWidth: CGFloat, in containerWidth: CGFloat, margin: CGFloat = 10) -> CGFloat {
        let half = tagWidth / 2
        let lo = min(containerWidth / 2, half + margin)
        let hi = max(containerWidth / 2, containerWidth - half - margin)
        return min(max(x, lo), hi)
    }
}

// MARK: - Shared Editorial Diorama Palette

enum DioramaPalette {
    static func paper(_ dark: Bool) -> Color {
        dark ? Color(red: 0.098, green: 0.094, blue: 0.086) : Color(red: 0.910, green: 0.882, blue: 0.827)
    }

    static func ink(_ dark: Bool) -> Color {
        dark ? Color(red: 0.929, green: 0.906, blue: 0.855) : Color(red: 0.106, green: 0.094, blue: 0.082)
    }

    static func muted(_ dark: Bool) -> Color {
        dark ? Color(red: 0.620, green: 0.588, blue: 0.537) : Color(red: 0.361, green: 0.333, blue: 0.294)
    }

    static func warn(_ dark: Bool) -> Color {
        dark ? Color(red: 0.816, green: 0.396, blue: 0.306) : Color(red: 0.722, green: 0.259, blue: 0.173)
    }

    static func tagFill(_ dark: Bool, highlighted: Bool) -> Color {
        if highlighted { return warn(dark) }
        return dark ? Color(red: 0.118, green: 0.110, blue: 0.102).opacity(0.95) : Color(red: 0.969, green: 0.945, blue: 0.894).opacity(0.96)
    }

    static func tagText(_ dark: Bool, highlighted: Bool) -> Color {
        if highlighted {
            return dark ? Color(red: 0.078, green: 0.071, blue: 0.063) : Color(red: 0.969, green: 0.945, blue: 0.894)
        }
        return ink(dark)
    }

    static func tagBorder(_ dark: Bool, highlighted: Bool) -> Color {
        if highlighted { return dark ? Color(red: 0.098, green: 0.094, blue: 0.086) : Color(red: 0.106, green: 0.094, blue: 0.082) }
        return dark ? Color(red: 0.45, green: 0.42, blue: 0.38) : Color(red: 0.18, green: 0.15, blue: 0.13)
    }
}

// MARK: - Full-Bleed Room Backdrop & Hand-Torn Paper Curtain

/// Renders a 16-bit `DioramaRoom` full-bleed with `.interpolation(.none)` anchored to keep the
/// wooden plank floor aligned cleanly. When `reserve > 0` on non-office rooms (such as `Clean Up`
/// and `Disk Usage` start spreads), paints a crisp pixelated hand-torn paper curtain across the
/// left `reserve` strip so Editorial typography sits on flat archival paper with zero card border.
struct DioramaBackdropView: View {
    let room: DioramaRoom
    var reserve: CGFloat = 0
    var paperOverride: Color? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let paper = paperOverride ?? DioramaPalette.paper(dark)

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height

            ZStack(alignment: .topLeading) {
                paper.frame(width: W, height: H)

                if room == .office, let spec = PixelArt.officeRoomSpec(dark: dark) {
                    officeRoomLayer(spec: spec, W: W, H: H)
                } else if room == .station, let img = PixelArt.room(.station, dark: dark) {
                    stationRoomLayer(img: img, W: W, H: H, dark: dark)
                } else if room == .workshop, let img = PixelArt.room(.workshop, dark: dark) {
                    workshopRoomLayer(img: img, W: W, H: H, dark: dark, paper: paper)
                } else if let img = PixelArt.room(room, dark: dark) {
                    mirrorTiledRoomLayer(img: img, W: W, H: H, dark: dark, paper: paper)
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func officeRoomLayer(spec: PixelArt.OfficeSpec, W: CGFloat, H: CGFloat) -> some View {
        let aspect = CGFloat(spec.image.width) / max(CGFloat(spec.image.height), 1)
        let g = DioramaLayout.officeGeometry(width: W, height: H, reserve: reserve, tearX: spec.tearX, imageAspect: aspect)

        Image(decorative: spec.image, scale: 1)
            .resizable()
            .interpolation(.none)
            .frame(width: g.drawW, height: g.drawH)
            .offset(x: g.drawX, y: g.drawY)
    }

    /// Renders `room-workshop` at full room height (keeping rafters, pegboard, window, hanging
    /// lamp, oil-can shelf and floor 100% visible) and extends the clean plaster-brick wall +
    /// ceiling beams + wood floor outward horizontally across wider viewports.
    @ViewBuilder
    private func workshopRoomLayer(img: CGImage, W: CGFloat, H: CGFloat, dark: Bool, paper: Color) -> some View {
        let aspect = CGFloat(img.width) / max(CGFloat(img.height), 1)
        let sceneLeft = reserve > 0 ? max(0, reserve - 26) : 0
        let sceneW = max(1, W - sceneLeft)
        let drawH = H
        let centerW = (drawH * aspect).rounded()
        let centerX = (sceneLeft + (sceneW - centerW) * 0.5).rounded()

        let leftFlank = PixelArt.roomSlice(.workshop, dark: dark, xStart: 0.0, xEnd: 0.055)
        let rightFlank = PixelArt.roomSlice(.workshop, dark: dark, xStart: 0.945, xEnd: 1.0)
        if let leftFlank {
            let flankAspect = CGFloat(leftFlank.width) / max(CGFloat(leftFlank.height), 1)
            let flankW = max(16, (drawH * flankAspect).rounded())
            let leftCount = centerX > sceneLeft ? Int(ceil((centerX - sceneLeft) / flankW)) + 1 : 0
            ForEach(0..<leftCount, id: \.self) { idx in
                let x = centerX - CGFloat(idx + 1) * flankW
                Image(decorative: leftFlank, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaleEffect(x: idx.isMultiple(of: 2) ? -1 : 1, y: 1)
                    .frame(width: flankW + 1, height: drawH)
                    .offset(x: x, y: 0)
            }
        }
        if let rightFlank {
            let flankAspect = CGFloat(rightFlank.width) / max(CGFloat(rightFlank.height), 1)
            let flankW = max(16, (drawH * flankAspect).rounded())
            let rightEdge = centerX + centerW
            let rightCount = rightEdge < W ? Int(ceil((W - rightEdge) / flankW)) + 1 : 0
            ForEach(0..<rightCount, id: \.self) { idx in
                let x = rightEdge + CGFloat(idx) * flankW
                Image(decorative: rightFlank, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaleEffect(x: idx.isMultiple(of: 2) ? -1 : 1, y: 1)
                    .frame(width: flankW + 1, height: drawH)
                    .offset(x: x, y: 0)
            }
        }

        Image(decorative: img, scale: 1)
            .resizable()
            .interpolation(.none)
            .frame(width: centerW, height: drawH)
            .offset(x: centerX, y: 0)

        if reserve > 0 {
            TornPaperCurtain(width: reserve, paper: paper, dark: dark)
                .frame(width: W, height: H)
        }
    }

    /// Renders `room-station` at full architectural height (twin lamps, arched railway windows,
    /// golden departure arrow sign, stone steps and raised platform), seamlessly tiling the
    /// arched waiting-hall bay leftward across wide panes while pinning the platform on the right.
    @ViewBuilder
    private func stationRoomLayer(img: CGImage, W: CGFloat, H: CGFloat, dark: Bool) -> some View {
        let aspect = CGFloat(img.width) / max(CGFloat(img.height), 1)
        let g = DioramaLayout.stationGeometry(width: W, height: H, imageAspect: aspect)

        if g.mainOriginX > 0, let bay = PixelArt.roomSlice(.station, dark: dark, xStart: 0.0, xEnd: 0.59) {
            let bayW = max(32, g.bayW.rounded())
            let count = Int(ceil(g.mainOriginX / bayW)) + 1
            ForEach(0..<count, id: \.self) { idx in
                let x = g.mainOriginX - CGFloat(idx + 1) * bayW
                Image(decorative: bay, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaleEffect(x: idx.isMultiple(of: 2) ? -1 : 1, y: 1)
                    .frame(width: bayW + 1, height: g.drawH)
                    .offset(x: x, y: g.drawY)
            }
        }

        Image(decorative: img, scale: 1)
            .resizable()
            .interpolation(.none)
            .frame(width: g.mainW + 1, height: g.drawH)
            .offset(x: g.mainOriginX, y: g.drawY)
    }

    /// Renders symmetric architectural rooms (`room-warehouse`, `room-control`) at full height
    /// using seamless mirror-tiled bays (`flipped | normal | flipped`) so ceiling beams, archive
    /// shelves, hanging lamps, steam manifold pipes and wooden floors span any width with zero
    /// seams and zero vertical cropping.
    @ViewBuilder
    private func mirrorTiledRoomLayer(img: CGImage, W: CGFloat, H: CGFloat, dark: Bool, paper: Color) -> some View {
        let aspect = CGFloat(img.width) / max(CGFloat(img.height), 1)
        let sceneLeft = reserve > 0 ? max(0, reserve - 26) : 0
        let sceneW = max(1, W - sceneLeft)
        let drawH = H
        let bayW = max(48, (drawH * aspect).rounded())
        let centerX = (sceneLeft + (sceneW - bayW) * 0.5).rounded()
        let leftCount = centerX > sceneLeft ? Int(ceil((centerX - sceneLeft) / bayW)) + 1 : 0
        let rightEdge = centerX + bayW
        let rightCount = rightEdge < W ? Int(ceil((W - rightEdge) / bayW)) + 1 : 0

        ForEach((-leftCount)...rightCount, id: \.self) { idx in
            let x = centerX + CGFloat(idx) * bayW
            let flipped = abs(idx) % 2 == 1
            Image(decorative: img, scale: 1)
                .resizable()
                .interpolation(.none)
                .scaleEffect(x: flipped ? -1 : 1, y: 1)
                .frame(width: bayW + 1, height: drawH)
                .offset(x: x, y: 0)
        }

        if reserve > 0 {
            TornPaperCurtain(width: reserve, paper: paper, dark: dark)
                .frame(width: W, height: H)
        }
    }
}

/// Crisp stepped-pixel hand-torn paper edge + coarse Bayer dither drop shadow used when a room
/// backdrop opens behind left-side Editorial copy (`Clean Up` and `Disk Usage` start spreads).
private struct TornPaperCurtain: View {
    let width: CGFloat
    let paper: Color
    let dark: Bool

    var body: some View {
        Canvas { ctx, size in
            let H = size.height
            let step: CGFloat = 6
            var pts: [CGPoint] = []
            var y: CGFloat = 0
            var i = 0
            while y <= H + step {
                let jitter = (sin(Double(i) * 1.13) * 5.0 + cos(Double(i) * 2.37) * 3.0).rounded()
                let x = (width + CGFloat(jitter) - 4).rounded()
                pts.append(CGPoint(x: x, y: y))
                y += step
                i += 1
            }

            // Coarse Bayer-stepped drop shadow onto the 16-bit room
            let shadow = dark ? Color.black.opacity(0.48) : Color(hex: 0x2A1E1A).opacity(0.24)
            for (idx, pt) in pts.enumerated() {
                ctx.fill(Path(CGRect(x: pt.x + 3, y: pt.y, width: 4, height: step)), with: .color(shadow))
                if idx.isMultiple(of: 2) {
                    ctx.fill(Path(CGRect(x: pt.x + 7, y: pt.y, width: 3, height: step)), with: .color(shadow.opacity(0.65)))
                }
            }

            // Fibrous pale torn rim (3 px stepped strip)
            var rim = Path()
            rim.move(to: .zero)
            for pt in pts { rim.addLine(to: CGPoint(x: pt.x + 3, y: pt.y)) }
            rim.addLine(to: CGPoint(x: 0, y: H))
            rim.closeSubpath()
            ctx.fill(rim, with: .color(dark ? Color(hex: 0x726C62) : Color(hex: 0xF7F1E4)))

            // Main flat archival paper surface (matches Editorial Broadsheet surface identically)
            var bodyPath = Path()
            bodyPath.move(to: .zero)
            for pt in pts { bodyPath.addLine(to: pt) }
            bodyPath.addLine(to: CGPoint(x: 0, y: H))
            bodyPath.closeSubpath()
            ctx.fill(bodyPath, with: .color(paper))
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Grounded Interactive Sprite & Plaquette Primitives

/// Renders a crisp nearest-neighbor 16-bit pixel sprite grounded on `floorY` with a flat ground
/// shadow ellipse, optional horizontal flip, hover lift, and one-shot reaction hop.
struct GroundedPixelSprite: View {
    let image: CGImage
    let height: CGFloat
    var facingLeft: Bool = false
    var isHovered: Bool = false
    var reaction: Int = 0
    var showShadow: Bool = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let aspect = CGFloat(image.width) / max(CGFloat(image.height), 1)
        let w = (height * aspect).rounded()
        let h = height.rounded()
        let shadowAlpha = scheme == .dark ? 0.42 : 0.22

        ZStack(alignment: .bottom) {
            if showShadow {
                Ellipse()
                    .fill(Color.black.opacity(shadowAlpha))
                    .frame(width: max(18, w * (isHovered ? 0.72 : 0.84)), height: max(5, h * 0.11))
                    .offset(y: 2)
            }
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
                .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
                .frame(width: w, height: h)
                .offset(y: isHovered && !reduceMotion ? -4 : 0)
                .keyframeAnimator(initialValue: CGFloat(0), trigger: reduceMotion ? 0 : reaction) { content, hop in
                    content.offset(y: -hop)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(6.0, duration: 0.11)
                        CubicKeyframe(-1.0, duration: 0.10)
                        SpringKeyframe(0, duration: 0.18, spring: .snappy)
                    }
                }
        }
        .frame(width: max(w, 20), height: h + 4, alignment: .bottom)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
    }
}

/// Crisp 0 pt Editorial nameplate anchored under a floor object or floating above it on hover.
struct DioramaNameplate: View {
    let title: String
    let detail: String
    var highlighted: Bool = false
    var hint: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let bg = DioramaPalette.tagFill(dark, highlighted: highlighted)
        let fg = DioramaPalette.tagText(dark, highlighted: highlighted)
        let border = DioramaPalette.tagBorder(dark, highlighted: highlighted)

        VStack(spacing: 1) {
            Text(verbatim: title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(fg)
                .lineLimit(1)
            Text(verbatim: hint ?? detail)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(fg.opacity(highlighted ? 0.88 : 0.75))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(bg)
        .overlay { Rectangle().strokeBorder(border, lineWidth: 1) }
        .fixedSize()
        .allowsHitTesting(false)
    }
}

/// Stepped 16-bit pixel-block steam puffs rising from chimneys (Mac machine & Processes boilers).
/// Runs strictly at ~3.5 fps ONLY when `intensity > 0.25 && !reduceMotion`; 0 fps when idle!
struct PixelSteamPuffs: View {
    let intensity: Double
    let dark: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let active = intensity > 0.25 && !reduceMotion
        Group {
            if active {
                TimelineView(.periodic(from: .now, by: 0.28)) { ctx in
                    let step = Int(ctx.date.timeIntervalSinceReferenceDate / 0.28) % 6
                    steamCanvas(phase: step)
                }
            } else if intensity > 0.25 {
                steamCanvas(phase: 1)
            }
        }
        .frame(width: 28, height: 28)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func steamCanvas(phase: Int) -> some View {
        let count = intensity > 0.75 ? 3 : intensity > 0.45 ? 2 : 1
        let puffFill = dark ? Color(hex: 0xEDE6D8).opacity(0.76) : Color(hex: 0xFCF7EC).opacity(0.86)
        let rim = dark ? Color(hex: 0x59627E).opacity(0.55) : Color(hex: 0x2A1E1A).opacity(0.35)

        return Canvas { ctx, size in
            let px: CGFloat = 3
            for idx in 0..<count {
                let p = (phase + idx * 2) % 6
                let progress = CGFloat(p) / 5.0
                let y = size.height - 6 - progress * (size.height - 10)
                let drift = CGFloat(((p + idx) % 3) - 1) * px
                let cx = size.width * 0.5 + drift
                let w: CGFloat = (idx == 0 ? 3 : 4) * px
                let h: CGFloat = 2 * px
                let alpha = 1.0 - progress * 0.55
                let rect = CGRect(x: (cx - w / 2).rounded(), y: y.rounded(), width: w, height: h)
                ctx.fill(Path(rect), with: .color(puffFill.opacity(alpha)))
                ctx.stroke(Path(rect), with: .color(rim.opacity(alpha)), lineWidth: 1)
            }
        }
    }
}

/// Crisp live pressure needle + firebox memory glow rendered inside `prop-boiler-cool`/`hot`.
struct BoilerLiveOverlay: View {
    let cpuFraction: Double
    let memoryFraction: Double
    let isHot: Bool
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Canvas { ctx, size in
            // 1. Live CPU needle centered inside the boiler's blank circular white dial (~45% down)
            let dialCenter = CGPoint(x: size.width * 0.50, y: size.height * 0.455)
            let needleLen = min(size.width, size.height) * 0.105
            let deg = DioramaLayout.boilerNeedleDegrees(cpuFraction: cpuFraction)
            let rad = (deg - 90.0) * .pi / 180.0
            var needle = Path()
            needle.move(to: dialCenter)
            needle.addLine(to: CGPoint(
                x: dialCenter.x + cos(rad) * needleLen,
                y: dialCenter.y + sin(rad) * needleLen
            ))
            let needleColor = cpuFraction >= 0.65 ? Color(hex: 0xC83E2B) : Color(hex: 0x2A1E1A)
            ctx.stroke(needle, with: .color(needleColor), style: StrokeStyle(lineWidth: 2, lineCap: .square))
            ctx.fill(
                Path(CGRect(x: dialCenter.x - 1.5, y: dialCenter.y - 1.5, width: 3, height: 3)),
                with: .color(Color(hex: 0x2A1E1A))
            )

            // 2. Subtle memory firebox bar along the bottom grate (~72% down)
            let barW = size.width * 0.42
            let barH: CGFloat = 3
            let barX = (size.width - barW) * 0.5
            let barY = size.height * 0.78
            let fillW = max(3, barW * CGFloat(min(max(memoryFraction, 0), 1)))
            let fillColor = isHot ? Color(hex: 0xF5CB6E) : Color(hex: 0x6F8DCC)
            ctx.fill(Path(CGRect(x: barX, y: barY, width: fillW, height: barH)), with: .color(fillColor.opacity(0.9)))
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Interactive wrapper that gives any floor prop or cast member clean pointing-hand cursor,
/// hover state tracking, click (and optional Command-click) handling, and full VoiceOver metadata.
struct InteractiveDioramaHotspot<Content: View>: View {
    let label: String
    var hint: String = ""
    let isHovered: Bool
    let setHovered: (Bool) -> Void
    let onTap: (_ commandPressed: Bool) -> Void
    @ViewBuilder let content: Content
    @State private var pushedCursor = false

    var body: some View {
        content
            .contentShape(Rectangle())
            .onHover { hovering in
                setHovered(hovering)
                if hovering && !pushedCursor {
                    NSCursor.pointingHand.push()
                    pushedCursor = true
                } else if !hovering && pushedCursor {
                    NSCursor.pop()
                    pushedCursor = false
                }
            }
            .onDisappear {
                if pushedCursor {
                    NSCursor.pop()
                    pushedCursor = false
                }
            }
            .onTapGesture {
                let cmd = NSEvent.modifierFlags.contains(.command)
                onTap(cmd)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityHint(Text(verbatim: hint))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap(false) }
    }
}
