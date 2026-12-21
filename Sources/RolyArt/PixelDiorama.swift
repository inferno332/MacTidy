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

    /// Computes a grounded patrol position (`-1...1`), facing direction, and inspect-pause flag for
    /// Roly's scanning walk cycle so he walks smoothly between stops and pauses to inspect instead
    /// of oscillating mechanically like a sine-wave sticker.
    public static func patrolStep(time: Double, cycleDuration: Double = 6.4) -> (offsetFraction: CGFloat, facingLeft: Bool, isInspecting: Bool) {
        guard time.isFinite, cycleDuration > 0 else { return (0, false, true) }
        let u = (time.truncatingRemainder(dividingBy: cycleDuration) + cycleDuration)
            .truncatingRemainder(dividingBy: cycleDuration) / cycleDuration
        // 0.00..0.34 walk right (-1 -> +1), 0.34..0.50 pause & inspect right,
        // 0.50..0.84 walk left (+1 -> -1), 0.84..1.00 pause & inspect left.
        if u < 0.34 {
            let p = u / 0.34
            let eased = p * p * (3 - 2 * p)
            return (CGFloat(-1.0 + 2.0 * eased), false, false)
        } else if u < 0.50 {
            return (1.0, false, true)
        } else if u < 0.84 {
            let p = (u - 0.50) / 0.34
            let eased = p * p * (3 - 2 * p)
            return (CGFloat(1.0 - 2.0 * eased), true, false)
        } else {
            return (-1.0, true, true)
        }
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
        let drawY = -(drawH - H) * 0.62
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

// MARK: - Quiet Studio Stage Environment Key

extension EnvironmentValues {
    /// When true, room backdrops render as a calm archival paper plinth without brick wallpaper
    /// or permanent floor nameplates (tooltip plaque appears cleanly on hover only).
    @Entry public var dioramaQuietStage: Bool = false
}

public extension View {
    func dioramaQuietStage(_ quiet: Bool = true) -> some View {
        environment(\.dioramaQuietStage, quiet)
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
    @Environment(\.dioramaQuietStage) private var quietStage

    var body: some View {
        let dark = scheme == .dark
        let paper = paperOverride ?? DioramaPalette.paper(dark)

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height

            ZStack(alignment: .topLeading) {
                if quietStage {
                    quietPlinthLayer(W: W, H: H, dark: dark, paper: paper)
                } else {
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
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
            .drawingGroup(opaque: true)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func quietPlinthLayer(W: CGFloat, H: CGFloat, dark: Bool, paper: Color) -> some View {
        let backdrop = dark ? Color(red: 0.116, green: 0.110, blue: 0.100) : Color(red: 0.896, green: 0.868, blue: 0.812)
        let horizon = DioramaPalette.ink(dark).opacity(0.08)
        let floorY = H * 0.84

        ZStack(alignment: .topLeading) {
            backdrop.frame(width: W, height: H)
            Rectangle()
                .fill(paper)
                .frame(width: W, height: max(0, H - floorY))
                .offset(y: floorY)
            Rectangle()
                .fill(horizon)
                .frame(width: W, height: 1)
                .offset(y: floorY)
        }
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

        if reserve > 0 {
            TornPaperCurtain(width: reserve, paper: paperOverride ?? DioramaPalette.paper(dark), dark: dark)
                .frame(width: W, height: H)
        }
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
            let step: CGFloat = 5
            var pts: [CGPoint] = []
            var y: CGFloat = 0
            var i = 0
            while y <= H + step {
                let d = Double(i)
                let jitter = (sin(d * 0.52) * 5.0 + cos(d * 1.19) * 3.0 + sin(d * 2.41) * 1.8).rounded()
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

// MARK: - Static Snapshot Sprite Primitive (Used by Offline ArtSheet ImageRenderer)

/// Renders a crisp nearest-neighbor 16-bit pixel sprite grounded on `floorY` with a floor-locked
/// contact shadow and optional static overlay content for offline `ArtSheet` snapshots.
struct GroundedPixelSprite<Overlay: View>: View {
    let image: CGImage
    let height: CGFloat
    var facingLeft: Bool = false
    var showShadow: Bool = true
    @ViewBuilder var overlay: (CGSize) -> Overlay

    @Environment(\.colorScheme) private var scheme

    init(
        image: CGImage,
        height: CGFloat,
        facingLeft: Bool = false,
        showShadow: Bool = true,
        @ViewBuilder overlay: @escaping (CGSize) -> Overlay
    ) {
        self.image = image
        self.height = height
        self.facingLeft = facingLeft
        self.showShadow = showShadow
        self.overlay = overlay
    }

    var body: some View {
        let aspect = CGFloat(image.width) / max(CGFloat(image.height), 1)
        let w = (height * aspect).rounded()
        let h = height.rounded()
        let shadowAlpha = scheme == .dark ? 0.44 : 0.24

        ZStack(alignment: .bottom) {
            if showShadow {
                Ellipse()
                    .fill(Color.black.opacity(shadowAlpha))
                    .frame(width: max(18, w * 0.84), height: max(5, h * 0.11))
                    .offset(y: 2)
            }

            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
                    .frame(width: w, height: h)
                overlay(CGSize(width: w, height: h))
            }
            .frame(width: w, height: h)
        }
        .frame(width: max(w, 20), height: h + 4, alignment: .bottom)
    }
}

extension GroundedPixelSprite where Overlay == EmptyView {
    init(
        image: CGImage,
        height: CGFloat,
        facingLeft: Bool = false,
        showShadow: Bool = true
    ) {
        self.init(
            image: image,
            height: height,
            facingLeft: facingLeft,
            showShadow: showShadow,
            overlay: { _ in EmptyView() }
        )
    }
}

/// Tactile 4.5 pt rounded nameplate anchored under a floor object or floating above it on hover.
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
        let shape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)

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
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3.5)
        .background {
            ZStack {
                shape.fill(Color.black.opacity(dark ? 0.35 : 0.14)).offset(y: 1)
                shape.fill(bg)
            }
        }
        .overlay { shape.strokeBorder(border, lineWidth: 1) }
        .fixedSize()
        .allowsHitTesting(false)
    }
}

/// Static 16-bit sculpted pixel-cluster steam plume used for offline `ArtSheet` snapshots
/// (live dioramas animate GPU steam clouds inside `BaseDioramaSKScene`).
struct PixelSteamPuffs: View {
    let intensity: Double
    let dark: Bool
    var seed: Int = 0

    var body: some View {
        let plumeH: CGFloat = 34 + CGFloat(min(max(intensity, 0), 1)) * 14
        Group {
            if intensity > 0.20 {
                steamCanvas(time: 0.7 + Double(seed) * 0.43)
            }
        }
        .frame(width: 44, height: plumeH)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func steamCanvas(time: Double) -> some View {
        let clamped = min(max(intensity, 0), 1)
        let puffCount = clamped > 0.65 ? 4 : clamped > 0.35 ? 3 : 2
        let speed = 0.48 + clamped * 0.55
        let bright = dark ? Color(hex: 0xF0EAE0) : Color(hex: 0xFDF9F0)
        let mid = dark ? Color(hex: 0xB9C0CE) : Color(hex: 0xDFD8C8)
        let shade = dark ? Color(hex: 0x6F7890) : Color(hex: 0xADA494)

        return Canvas { ctx, size in
            let px: CGFloat = 2
            let baseX = size.width * 0.42
            let baseY = size.height - 2

            func block(_ gx: CGFloat, _ gy: CGFloat, _ gw: Int, _ gh: Int, _ color: Color, _ alpha: Double) {
                guard alpha > 0.03 else { return }
                let x = (gx / px).rounded() * px
                let y = (gy / px).rounded() * px
                ctx.fill(
                    Path(CGRect(x: x, y: y, width: CGFloat(gw) * px, height: CGFloat(gh) * px)),
                    with: .color(color.opacity(alpha))
                )
            }

            for idx in 0..<puffCount {
                let offset = Double(idx) / Double(puffCount) + Double(seed) * 0.31
                let p = (time * speed + offset).truncatingRemainder(dividingBy: 1.0)
                // Smooth deceleration as steam cools and rises, drifting gently downwind
                let rise = (1.0 - pow(1.0 - p, 1.35)) * Double(size.height - 8)
                let wind = pow(p, 1.25) * (6.0 + clamped * 5.0)
                let sway = sin(p * .pi * 2.5 + Double(seed + idx) * 1.7) * 2.2
                let cx = baseX + CGFloat(wind + sway)
                let cy = baseY - CGFloat(rise)

                // Smooth fade-in right at chimney mouth, smooth fade-out at top
                let fadeIn = min(1.0, p / 0.14)
                let fadeOut = max(0.0, 1.0 - max(0.0, (p - 0.52) / 0.48))
                let alpha = fadeIn * fadeOut * (dark ? 0.80 : 0.88)

                if p < 0.22 {
                    // Stage 0: tight compact puff leaving the chimney mouth
                    block(cx - px, cy - px, 2, 1, bright, alpha)
                    block(cx - 2 * px, cy, 3, 1, mid, alpha)
                    block(cx - px, cy + px, 2, 1, shade, alpha * 0.85)
                } else if p < 0.62 {
                    // Stage 1: sculpted rounded 16-bit cloud cluster (bright crown + warm-gray underside)
                    block(cx - 2 * px, cy - 2 * px, 3, 1, bright, alpha)
                    block(cx - 3 * px, cy - px, 5, 2, bright, alpha * 0.96)
                    block(cx + px, cy - px, 2, 2, mid, alpha * 0.90)
                    block(cx - 2 * px, cy + px, 4, 1, mid, alpha * 0.85)
                    block(cx - px, cy + 2 * px, 3, 1, shade, alpha * 0.72)
                } else {
                    // Stage 2: expanding & breaking into soft drifting pixel wisps
                    let spread = CGFloat((p - 0.62) / 0.38) * 3.5 * px
                    block(cx - 2 * px - spread * 0.4, cy - px, 3, 1, bright, alpha * 0.88)
                    block(cx - px, cy, 2, 1, mid, alpha * 0.78)
                    block(cx + 2 * px + spread * 0.6, cy - 2 * px, 2, 1, bright, alpha * 0.70)
                    block(cx - 3 * px - spread * 0.5, cy + px, 1, 1, shade, alpha * 0.55)
                }
            }
        }
    }
}

/// Static snapshot CRT oscilloscope, analog dial needle, and activity LED for `ArtSheet`
/// (live animation runs on GPU inside `OfficeSKScene`).
struct MacMachineOverlay: View {
    let cpuFraction: Double
    let isHot: Bool
    let size: CGSize

    var body: some View {
        overlayCanvas(time: 0.4)
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func overlayCanvas(time: Double) -> some View {
        let cpu = min(max(cpuFraction.isFinite ? cpuFraction : 0, 0), 1)
        let traceColor = isHot || cpu >= 0.75
            ? Color(hex: 0xF06A52)
            : cpu >= 0.40 ? Color(hex: 0xF5CB6E) : Color(hex: 0x62D89A)
        let scrollSpeed = 1.4 + cpu * 3.8

        return Canvas { ctx, s in
            let px: CGFloat = max(1, (s.width / 46.0).rounded())

            // 1. Clean CRT glass interior covering the static baked dots inside the bezel
            let scrX = s.width * 0.145
            let scrY = s.height * 0.44
            let scrW = s.width * 0.315
            let scrH = s.height * 0.215
            ctx.fill(Path(CGRect(x: scrX, y: scrY, width: scrW, height: scrH)), with: .color(Color(hex: 0x192638)))

            // Subtle stepped pixel oscilloscope waveform driven by live CPU %
            let cols = max(6, Int(scrW / px))
            let midY = scrY + scrH * 0.52
            let amp = (scrH * 0.12) + (scrH * 0.30) * CGFloat(cpu)
            for c in 0..<cols {
                let u = Double(c) / Double(max(1, cols - 1))
                let phase = u * (2.6 + cpu * 2.4) * .pi * 2.0 - time * scrollSpeed
                let wave = sin(phase) * (0.65 + 0.35 * cos(phase * 0.47 + 0.8))
                let x = scrX + CGFloat(c) * px
                let y = (midY - CGFloat(wave) * amp).rounded()
                let clampedY = min(max(y, scrY + px), scrY + scrH - 2 * px)
                ctx.fill(Path(CGRect(x: x, y: clampedY, width: px, height: px)), with: .color(traceColor))
                // Soft phosphor trail pixel directly below bright peak
                ctx.fill(Path(CGRect(x: x, y: clampedY + px, width: px, height: px)), with: .color(traceColor.opacity(0.28)))
            }

            // 2. Live CPU analog dial needle inside the right circular white gauge (cx=0.659, cy=0.500)
            let dialC = CGPoint(x: s.width * 0.659, y: s.height * 0.500)
            let dialR = s.width * 0.068
            ctx.fill(Path(ellipseIn: CGRect(x: dialC.x - dialR, y: dialC.y - dialR, width: dialR * 2, height: dialR * 2)),
                     with: .color(Color(hex: 0xF3EDE0)))
            let tremor = (isHot || cpu >= 0.65) ? sin(time * 24.0) * 3.0 : 0.0
            let deg = DioramaLayout.boilerNeedleDegrees(cpuFraction: cpu) + tremor
            let rad = (deg - 90.0) * .pi / 180.0
            var needle = Path()
            needle.move(to: dialC)
            needle.addLine(to: CGPoint(x: dialC.x + cos(rad) * (dialR * 0.88), y: dialC.y + sin(rad) * (dialR * 0.88)))
            ctx.stroke(needle, with: .color(cpu >= 0.7 ? Color(hex: 0xC83E2B) : Color(hex: 0x2A1E1A)), style: StrokeStyle(lineWidth: 1.5, lineCap: .square))
            ctx.fill(Path(CGRect(x: dialC.x - 1, y: dialC.y - 1, width: 2, height: 2)), with: .color(Color(hex: 0x2A1E1A)))

            // 3. Subtle blinking amber activity LED (cx=0.715, cy=0.655)
            let blink = Int(time * (1.5 + cpu * 3.5)).isMultiple(of: 2)
            if blink {
                let lx = (s.width * 0.708).rounded()
                let ly = (s.height * 0.642).rounded()
                ctx.fill(Path(CGRect(x: lx, y: ly, width: px * 1.4, height: px * 1.4)), with: .color(Color(hex: 0xFFF2B2).opacity(0.85)))
            }
        }
    }
}

/// Static snapshot boiler gauge needle + 5-slot firebox embers for `ArtSheet`
/// (live animation runs on GPU inside `ControlRoomSKScene`).
struct BoilerLiveOverlay: View {
    let cpuFraction: Double
    let memoryFraction: Double
    let isHot: Bool
    let size: CGSize
    var seed: Int = 0

    var body: some View {
        boilerCanvas(time: Double(seed) * 0.7)
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func boilerCanvas(time: Double) -> some View {
        let cpu = min(max(cpuFraction.isFinite ? cpuFraction : 0, 0), 1)
        let mem = min(max(memoryFraction.isFinite ? memoryFraction : 0, 0), 1)

        return Canvas { ctx, s in
            // 1. Live CPU needle centered inside the boiler's white dial (cx=0.495, cy=0.460)
            let dialCenter = CGPoint(x: s.width * 0.495, y: s.height * 0.460)
            let needleLen = min(s.width, s.height) * 0.115
            let quiver = cpu >= 0.55 ? sin(time * 22.0 + Double(seed) * 2.1) * (2.5 + cpu * 3.0) : 0.0
            let deg = DioramaLayout.boilerNeedleDegrees(cpuFraction: cpu) + quiver
            let rad = (deg - 90.0) * .pi / 180.0
            var needle = Path()
            needle.move(to: dialCenter)
            needle.addLine(to: CGPoint(
                x: dialCenter.x + cos(rad) * needleLen,
                y: dialCenter.y + sin(rad) * needleLen
            ))
            let needleColor = cpu >= 0.65 ? Color(hex: 0xC83E2B) : Color(hex: 0x2A1E1A)
            ctx.stroke(needle, with: .color(needleColor), style: StrokeStyle(lineWidth: 1.75, lineCap: .square))
            ctx.fill(
                Path(CGRect(x: dialCenter.x - 1.5, y: dialCenter.y - 1.5, width: 3, height: 3)),
                with: .color(Color(hex: 0x2A1E1A))
            )

            // 2. Live 5-slot furnace firebox embers strictly inside the vertical grate openings (y = 0.64...0.76)
            let slotXs: [CGFloat] = [0.305, 0.400, 0.495, 0.590, 0.685]
            let slotW = max(2, (s.width * 0.055).rounded())
            let grateTop = s.height * 0.640
            let grateBottom = s.height * 0.762
            let grateH = grateBottom - grateTop
            let baseFill = 0.25 + mem * 0.72

            for (idx, fx) in slotXs.enumerated() {
                let flicker = isHot
                    ? 0.80 + 0.20 * sin(time * 11.0 + Double(idx * 2 + seed) * 1.4)
                    : 0.90 + 0.10 * sin(time * 4.5 + Double(idx + seed) * 1.1)
                let h = max(2, (grateH * CGFloat(baseFill * flicker)).rounded())
                let x = (s.width * fx - slotW * 0.5).rounded()
                let y = (grateBottom - h).rounded()

                let tipColor = isHot ? Color(hex: 0xE87A35) : Color(hex: 0x5E82C4)
                let coreColor = isHot ? Color(hex: 0xFBE08C) : Color(hex: 0x9AC0EE)
                ctx.fill(Path(CGRect(x: x, y: y, width: slotW, height: h)), with: .color(tipColor.opacity(isHot ? 0.82 : 0.55)))
                let coreH = max(1, (h * 0.50).rounded())
                ctx.fill(Path(CGRect(x: x, y: grateBottom - coreH, width: slotW, height: coreH)), with: .color(coreColor.opacity(isHot ? 0.90 : 0.65)))
            }
        }
    }
}
