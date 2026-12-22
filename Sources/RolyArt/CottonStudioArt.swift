// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreGraphics
import ImageIO
import SwiftUI

/// Studio-lit 300gsm cold-press cotton & Charcoal Cotton Rag artwork plates for Roly.
public enum CottonPlate: String, CaseIterable, Sendable {
    case overview
    case cenote
    case knolling
    case system
    case history
    case margin
    case corner

    /// Fraction of the plate's leading width that is pure uninterrupted paper margin.
    public var cleanLeadingFraction: CGFloat {
        switch self {
        case .overview: 0.28
        case .cenote: 0.20
        case .knolling: 0.18
        case .system: 0.20
        case .history: 0.20
        case .margin: 0.46
        case .corner: 0.30
        }
    }

    /// Fraction from the plate's left edge where the visible tear / masking tape begins.
    public var tearStartFraction: CGFloat {
        switch self {
        case .overview: 0.38
        case .cenote: 0.26
        case .knolling: 0.22
        case .system: 0.25
        case .history: 0.25
        case .margin: 0.58
        case .corner: 0.42
        }
    }
}

/// Thread-safe loader and canonical paper color tokens for "The Archivist's Cotton Sheet".
public enum CottonStudioArt {
    public static let lightPaperRGB: (red: Double, green: Double, blue: Double) = (0.925, 0.902, 0.855)
    public static let darkPaperRGB: (red: Double, green: Double, blue: Double) = (0.133, 0.125, 0.114)

    public static func paperColor(_ scheme: ColorScheme) -> Color {
        let c = scheme == .dark ? darkPaperRGB : lightPaperRGB
        return Color(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: 1)
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: CGImage] = [:]
    nonisolated(unsafe) private static var stripCache: [String: CGImage] = [:]

    public static func plate(_ plate: CottonPlate, dark: Bool) -> CGImage? {
        let key = "cotton-\(plate.rawValue)-\(dark ? "dark" : "light")"
        return loadJPEG(named: key)
    }

    /// Seamless 512x512 periodic master archival sheet tile synchronized 1:1 across all 14 plates.
    public static func paperSheet(dark: Bool) -> CGImage? {
        loadJPEG(named: dark ? "cotton-sheet-dark" : "cotton-sheet-light")
    }

    /// Returns the cropped pure left paper margin of `plate` in the exact same `CGColorSpace` for C0 mirror tiling.
    public static func cleanPaperStrip(_ plate: CottonPlate, dark: Bool) -> CGImage? {
        let key = "strip-\(plate.rawValue)-\(dark ? "dark" : "light")"
        lock.lock()
        if let hit = stripCache[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let full = Self.plate(plate, dark: dark) else { return nil }
        let stripW = max(24, Int(CGFloat(full.width) * plate.cleanLeadingFraction))
        guard let cropped = full.cropping(to: CGRect(x: 0, y: 0, width: stripW, height: full.height)) else {
            return nil
        }

        lock.lock()
        stripCache[key] = cropped
        lock.unlock()
        return cropped
    }

    public static func appIcon() -> CGImage? {
        loadJPEG(named: "cotton-app-icon")
    }

    private static func loadJPEG(named name: String) -> CGImage? {
        lock.lock()
        if let hit = cache[name] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let url = Bundle.module.url(forResource: name, withExtension: "jpg", subdirectory: "Cotton")
                ?? Bundle.module.url(forResource: name, withExtension: "jpg"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil)
        else {
            return nil
        }

        lock.lock()
        cache[name] = img
        lock.unlock()
        return img
    }
}

/// Tiles the pure photographic cotton / Charcoal Rag paper texture across any surface using the exact
/// `CGImage` color pipeline so `AppsView` split panes and `RootView` backdrops match 100% seamlessly.
public struct CottonPaperFill: View {
    @Environment(\.colorScheme) private var scheme

    public init() {}

    public var body: some View {
        let dark = scheme == .dark
        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            let W = max(1, size.width)
            let H = max(1, size.height)
            guard let tile = CottonStudioArt.paperSheet(dark: dark) else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CottonStudioArt.paperColor(scheme)))
                return
            }
            let tileSize: CGFloat = 512
            let resolved = context.resolve(Image(decorative: tile, scale: 1))
            var curY: CGFloat = 0
            while curY < H {
                var curX: CGFloat = 0
                while curX < W {
                    context.draw(resolved, in: CGRect(x: curX, y: curY, width: tileSize, height: tileSize))
                    curX += tileSize
                }
                curY += tileSize
            }
        }
        .accessibilityHidden(true)
    }
}

/// Full-window C0-continuous cotton/charcoal backdrop: draws the full unclipped studio artwork anchored to
/// the trailing edge of the window (ensuring Roly and the right studio scene are NEVER cropped off on the right),
/// and mirror-extends the artwork's own pure leading paper strip leftward to `x = 0` so there is ZERO
/// color-space or luminance seam anywhere across the window!
public struct CottonSeamlessBackdrop: View {
    public let plate: CottonPlate
    /// Minimum X coordinate where the torn edge is allowed to start (keeps left UI typography clear).
    public var reservedLeftWidth: CGFloat = 0
    public var scale: CGFloat = 1.0

    @Environment(\.colorScheme) private var scheme

    public init(
        plate: CottonPlate,
        reservedLeftWidth: CGFloat = 0,
        scale: CGFloat = 1.0
    ) {
        self.plate = plate
        self.reservedLeftWidth = reservedLeftWidth
        self.scale = scale
    }

    /// Computes the destination frame of `plate` inside `size` so the left torn edge clears `reservedLeftWidth`
    /// and Roly + props stay completely unclipped on the trailing edge.
    public static func artRect(
        plate: CottonPlate,
        dark: Bool,
        in size: CGSize,
        reservedLeftWidth: CGFloat,
        scale: CGFloat = 1.0
    ) -> CGRect {
        let W = max(1, size.width)
        let H = max(1, size.height)
        guard let cg = CottonStudioArt.plate(plate, dark: dark) else {
            return CGRect(origin: .zero, size: size)
        }
        let imgAspect = CGFloat(cg.width) / max(1, CGFloat(cg.height))
        let isIsland = (plate == .knolling || plate == .cenote)

        if isIsland && reservedLeftWidth > 0 {
            let availRightW = max(180, W - reservedLeftWidth)
            let sceneSpan = max(0.35, 1.0 - plate.tearStartFraction + 0.02)
            let fitDrawW = ceil(availRightW / sceneSpan)
            let baseDrawW = min(ceil(H * imgAspect), fitDrawW)
            let drawW = ceil(baseDrawW * scale)
            let drawH = ceil(drawW / imgAspect)
            let drawY = floor((H - drawH) * 0.5)
            let artMinX = floor(W - drawW)
            return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
        }

        let drawH = H * scale
        let drawW = ceil(drawH * imgAspect)
        let drawY = (H - drawH) * 0.5
        let defaultMinX = W - drawW
        let tearXAtDefault = defaultMinX + drawW * plate.tearStartFraction
        let pushRight = max(0, reservedLeftWidth - tearXAtDefault)
        let maxPush = drawW * (plate == .margin ? 0.14 : 0.22)
        let artMinX = floor(defaultMinX + min(pushRight, maxPush))
        return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
    }

    public var body: some View {
        let dark = scheme == .dark

        Canvas(opaque: true, rendersAsynchronously: false) { context, size in
            let W = max(1, size.width)
            let H = max(1, size.height)
            guard let cg = CottonStudioArt.plate(plate, dark: dark) else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CottonStudioArt.paperColor(scheme)))
                return
            }

            let rect = Self.artRect(
                plate: plate,
                dark: dark,
                in: size,
                reservedLeftWidth: reservedLeftWidth,
                scale: scale
            )
            let artMinX = rect.minX
            let drawY = rect.minY
            let drawW = rect.width
            let drawH = rect.height
            let needsBackdropFill = artMinX > 0 || drawY > 0 || (drawY + drawH) < H

            // Fill any exposed paper margin around the plate using the unified periodic master paper sheet
            // so every split pane, header, and studio stage across the entire app shares one unbroken sheet.
            if needsBackdropFill, let tile = CottonStudioArt.paperSheet(dark: dark) {
                let resolvedTile = context.resolve(Image(decorative: tile, scale: 1))
                let tileSize: CGFloat = 512
                var curY: CGFloat = 0
                while curY < H {
                    var curX: CGFloat = 0
                    while curX < W {
                        context.draw(resolvedTile, in: CGRect(x: curX, y: curY, width: tileSize, height: tileSize))
                        curX += tileSize
                    }
                    curY += tileSize
                }
            }

            let resolvedArt = context.resolve(Image(decorative: cg, scale: 1))
            if needsBackdropFill {
                context.drawLayer { layer in
                    layer.draw(resolvedArt, in: rect)
                    let feather = min(26, min(drawW, drawH) * 0.05)
                    layer.blendMode = .destinationOut
                    if artMinX > 0 {
                        let leftFade = CGRect(x: artMinX - 1, y: drawY - 1, width: feather, height: drawH + 2)
                        layer.fill(
                            Path(leftFade),
                            with: .linearGradient(
                                Gradient(colors: [.white, .white.opacity(0)]),
                                startPoint: CGPoint(x: leftFade.minX, y: leftFade.midY),
                                endPoint: CGPoint(x: leftFade.maxX, y: leftFade.midY)
                            )
                        )
                    }
                    if drawY > 0 {
                        let topFade = CGRect(x: artMinX - 1, y: drawY - 1, width: drawW + 2, height: feather)
                        layer.fill(
                            Path(topFade),
                            with: .linearGradient(
                                Gradient(colors: [.white, .white.opacity(0)]),
                                startPoint: CGPoint(x: topFade.midX, y: topFade.minY),
                                endPoint: CGPoint(x: topFade.midX, y: topFade.maxY)
                            )
                        )
                    }
                    if (drawY + drawH) < H {
                        let botFade = CGRect(x: artMinX - 1, y: rect.maxY - feather + 1, width: drawW + 2, height: feather)
                        layer.fill(
                            Path(botFade),
                            with: .linearGradient(
                                Gradient(colors: [.white.opacity(0), .white]),
                                startPoint: CGPoint(x: botFade.midX, y: botFade.minY),
                                endPoint: CGPoint(x: botFade.midX, y: botFade.maxY)
                            )
                        )
                    }
                }
            } else {
                context.draw(resolvedArt, in: rect)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Compact 3-ply torn corner peel for the Menu Bar Companion popover header.
public struct CottonCornerPeelView: View {
    public var thermalFraction: Double = 0
    @Environment(\.colorScheme) private var scheme

    public init(thermalFraction: Double = 0) {
        self.thermalFraction = min(max(thermalFraction, 0), 1)
    }

    public var body: some View {
        let dark = scheme == .dark

        ZStack(alignment: .topTrailing) {
            CottonSeamlessBackdrop(plate: .corner, reservedLeftWidth: 165)

            if thermalFraction > 0.15 {
                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.72, blue: 0.32, opacity: (dark ? 0.28 : 0.16) * thermalFraction),
                        .clear,
                    ],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 150
                )
                .blendMode(.screen)
                .allowsHitTesting(false)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

// MARK: - Live Data-Driven Gallery Stages

/// Environment key passing the left cotton column width into full-window `Cotton*Stage` views
/// so their torn edge always clears the left typography while keeping Roly unclipped on the right.
public extension EnvironmentValues {
    @Entry var cottonReservedLeftWidth: CGFloat = 0
}

/// Full-height Overview & Night Watch stage.
public struct CottonOverviewStage: View {
    public let cpuPercent: Double
    public let memoryPercent: Double
    public let diskPercent: Double
    public var onSelectPart: ((OfficePart) -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        cpuPercent: Double,
        memoryPercent: Double,
        diskPercent: Double,
        onSelectPart: ((OfficePart) -> Void)? = nil
    ) {
        self.cpuPercent = min(max(cpuPercent, 0), 100)
        self.memoryPercent = min(max(memoryPercent, 0), 100)
        self.diskPercent = min(max(diskPercent, 0), 100)
        self.onSelectPart = onSelectPart
    }

    public var body: some View {
        let dark = scheme == .dark
        let cpuFrac = cpuPercent / 100.0

        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)

            ZStack {
                CottonSeamlessBackdrop(plate: .overview, reservedLeftWidth: reservedLeft)

                let lampAlpha = dark ? (0.08 + cpuFrac * 0.36) : (0.03 + cpuFrac * 0.15)
                let lampRadius = min(W, H) * CGFloat(0.28 + cpuFrac * 0.24)
                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.76, blue: 0.36, opacity: lampAlpha),
                        Color(.sRGB, red: 0.92, green: 0.48, blue: 0.20, opacity: lampAlpha * 0.35),
                        .clear,
                    ],
                    center: UnitPoint(x: dark ? 0.74 : 0.76, y: dark ? 0.48 : 0.45),
                    startRadius: 12,
                    endRadius: max(60, lampRadius)
                )
                .blendMode(.screen)
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: Int(cpuPercent / 4))

                if let onSelectPart {
                    let stageX = max(reservedLeft + 24, W * 0.56)
                    let stageW = max(80, W - stageX - 24)
                    Button { onSelectPart(.roly) } label: {
                        Color.clear.frame(width: stageW, height: H * 0.42).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(x: stageX + stageW * 0.5, y: H * 0.42)
                    .accessibilityHidden(true)

                    Button { onSelectPart(.memory) } label: {
                        Color.clear.frame(width: stageW, height: H * 0.34).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(x: stageX + stageW * 0.5, y: H * 0.78)
                    .accessibilityHidden(true)
                }
            }
            .frame(width: W, height: H)
        }
    }
}

/// Sculpted 7-Layer Paper Cenote stage for `Disk Usage`.
/// 7-Layer Sculpted Torn-Paper Cenote Well stage for `Disk Usage`.
/// Connects real directories/volumes to the 5 sculpted paper ledges, projects a warm light cone from Roly's
/// brass spyglass onto the hovered stratum, pulses the abyss lantern while scanning, and dives smoothly via
/// GPU `.scaleEffect` as the user drills deeper into subfolders.
public struct CottonCenoteStage: View {
    public let usedFraction: Double
    public let drillDepth: Int
    public let highlightedStratum: Int?
    public let strata: [SceneItem]
    public let highlightedID: String?
    public let isScanning: Bool
    public let currentFolderName: String?
    public var onSelectStratum: ((String) -> Void)?
    public var onHoverStratum: ((String?) -> Void)?
    public var onAscend: (() -> Void)?
    public var onTapCore: (() -> Void)?

    @State private var localHoveredID: String?
    @State private var scanPulse = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        usedFraction: Double,
        drillDepth: Int = 0,
        highlightedStratum: Int? = nil,
        strata: [SceneItem] = [],
        highlightedID: String? = nil,
        isScanning: Bool = false,
        currentFolderName: String? = nil,
        onSelectStratum: ((String) -> Void)? = nil,
        onHoverStratum: ((String?) -> Void)? = nil,
        onAscend: (() -> Void)? = nil,
        onTapCore: (() -> Void)? = nil
    ) {
        self.usedFraction = min(max(usedFraction, 0), 1)
        self.drillDepth = max(0, drillDepth)
        self.highlightedStratum = highlightedStratum
        self.strata = Array(strata.prefix(5))
        self.highlightedID = highlightedID
        self.isScanning = isScanning
        self.currentFolderName = currentFolderName
        self.onSelectStratum = onSelectStratum
        self.onHoverStratum = onHoverStratum
        self.onAscend = onAscend
        self.onTapCore = onTapCore
    }

    /// Geological mineral palette shared 1:1 between Cenote stratum pins, Treemap tiles, and List rank dots.
    public static func mineralColor(rank: Int, dark: Bool) -> Color {
        switch rank {
        case 0:
            return dark
                ? Color(.sRGB, red: 0.92, green: 0.65, blue: 0.31, opacity: 1)
                : Color(.sRGB, red: 0.78, green: 0.49, blue: 0.17, opacity: 1)
        case 1:
            return dark
                ? Color(.sRGB, red: 0.30, green: 0.62, blue: 0.67, opacity: 1)
                : Color(.sRGB, red: 0.15, green: 0.40, blue: 0.45, opacity: 1)
        case 2:
            return dark
                ? Color(.sRGB, red: 0.42, green: 0.58, blue: 0.76, opacity: 1)
                : Color(.sRGB, red: 0.24, green: 0.38, blue: 0.54, opacity: 1)
        case 3:
            return dark
                ? Color(.sRGB, red: 0.41, green: 0.67, blue: 0.56, opacity: 1)
                : Color(.sRGB, red: 0.23, green: 0.46, blue: 0.36, opacity: 1)
        default:
            return dark
                ? Color(.sRGB, red: 0.75, green: 0.50, blue: 0.40, opacity: 1)
                : Color(.sRGB, red: 0.58, green: 0.35, blue: 0.26, opacity: 1)
        }
    }

    // Measured terrace coordinates (Rank 0 = deepest core chamber -> Rank 4 = outer rim), keeping Roly & spyglass clear.
    private static let lightLedges: [UnitPoint] = [
        UnitPoint(x: 0.625, y: 0.640),
        UnitPoint(x: 0.735, y: 0.505),
        UnitPoint(x: 0.455, y: 0.575),
        UnitPoint(x: 0.760, y: 0.325),
        UnitPoint(x: 0.565, y: 0.810),
    ]
    private static let darkLedges: [UnitPoint] = [
        UnitPoint(x: 0.595, y: 0.635),
        UnitPoint(x: 0.490, y: 0.510),
        UnitPoint(x: 0.730, y: 0.585),
        UnitPoint(x: 0.460, y: 0.335),
        UnitPoint(x: 0.600, y: 0.820),
    ]

    private var activeIndex: Int? {
        if let localHoveredID, let idx = strata.firstIndex(where: { $0.id == localHoveredID }) {
            return idx
        }
        if let highlightedID, let idx = strata.firstIndex(where: { $0.id == highlightedID }) {
            return idx
        }
        if let highlightedStratum {
            return min(max(highlightedStratum, 0), 4)
        }
        return nil
    }

    public var body: some View {
        let dark = scheme == .dark
        let ledges = dark ? Self.darkLedges : Self.lightLedges
        let coreUV = dark ? UnitPoint(x: 0.595, y: 0.675) : UnitPoint(x: 0.625, y: 0.680)
        let spyglassUV = dark ? UnitPoint(x: 0.642, y: 0.468) : UnitPoint(x: 0.583, y: 0.454)
        let zoom: CGFloat = reduceMotion ? 1.0 : min(1.36, 1.0 + CGFloat(drillDepth) * 0.11)

        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)
            let baseRect = CottonSeamlessBackdrop.artRect(
                plate: .cenote,
                dark: dark,
                in: geo.size,
                reservedLeftWidth: reservedLeft,
                scale: 1.0
            )
            let coreX = baseRect.minX + baseRect.width * coreUV.x
            let coreY = baseRect.minY + baseRect.height * coreUV.y
            let coreAnchor = UnitPoint(
                x: min(max(coreX / W, 0.2), 0.95),
                y: min(max(coreY / H, 0.2), 0.95)
            )
            let tipBaseX = baseRect.minX + baseRect.width * spyglassUV.x
            let tipBaseY = baseRect.minY + baseRect.height * spyglassUV.y
            let tipX = coreX + (tipBaseX - coreX) * zoom
            let tipY = coreY + (tipBaseY - coreY) * zoom

            ZStack {
                // Continuous paper backing so smooth GPU .scaleEffect dives never expose a border seam.
                CottonPaperFill()

                // Zooming sculpted 7-layer cenote well + living core lantern
                ZStack {
                    CottonSeamlessBackdrop(plate: .cenote, reservedLeftWidth: reservedLeft, scale: 1.0)

                    let pulseMul: CGFloat = (isScanning && !reduceMotion && scanPulse) ? 1.28 : 1.0
                    let glowSize = min(W, baseRect.height) * CGFloat(0.15 + usedFraction * 0.14) * pulseMul
                    RadialGradient(
                        colors: [
                            Color(
                                .sRGB,
                                red: 1.0,
                                green: 0.77,
                                blue: 0.36,
                                opacity: (dark ? 0.42 : 0.28) * max(0.40, usedFraction) * (isScanning && scanPulse ? 1.25 : 1.0)
                            ),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 3,
                        endRadius: max(36, glowSize)
                    )
                    .frame(width: glowSize * 2, height: glowSize * 2)
                    .position(x: coreX, y: coreY)
                    .blendMode(.screen)
                    .allowsHitTesting(false)

                    if isScanning && !reduceMotion {
                        Circle()
                            .strokeBorder(
                                Color(.sRGB, red: 1.0, green: 0.84, blue: 0.48, opacity: scanPulse ? 0.0 : (dark ? 0.48 : 0.38)),
                                lineWidth: 1.8
                            )
                            .frame(
                                width: baseRect.height * (scanPulse ? 0.56 : 0.14),
                                height: baseRect.height * (scanPulse ? 0.56 : 0.14)
                            )
                            .position(x: coreX, y: coreY)
                            .allowsHitTesting(false)
                    }
                }
                .scaleEffect(zoom, anchor: coreAnchor)
                .animation(reduceMotion ? nil : Animation.spring(duration: 0.56, bounce: 0.08), value: drillDepth)

                // Roly's brass spyglass light cone & gliding terrace spotlight when hovering a folder/stratum
                if let activeIdx = activeIndex {
                    let uv = ledges[activeIdx % ledges.count]
                    let bx = baseRect.minX + baseRect.width * uv.x
                    let by = baseRect.minY + baseRect.height * uv.y
                    let targetX = min(W - 52, max(reservedLeft + 52, coreX + (bx - coreX) * zoom))
                    let targetY = min(H - 28, max(28, coreY + (by - coreY) * zoom))
                    let dx = targetX - tipX
                    let dy = targetY - tipY
                    let len = max(1, hypot(dx, dy))
                    let perpX = -dy / len
                    let perpY = dx / len
                    let spread: CGFloat = 46

                    Canvas { context, _ in
                        var cone = Path()
                        cone.move(to: CGPoint(x: tipX, y: tipY))
                        cone.addLine(to: CGPoint(x: targetX + perpX * spread, y: targetY + perpY * spread))
                        cone.addLine(to: CGPoint(x: targetX - perpX * spread, y: targetY - perpY * spread))
                        cone.closeSubpath()
                        context.fill(
                            cone,
                            with: .linearGradient(
                                Gradient(colors: [
                                    Color(.sRGB, red: 1.0, green: 0.88, blue: 0.58, opacity: dark ? 0.24 : 0.18),
                                    Color(.sRGB, red: 1.0, green: 0.82, blue: 0.44, opacity: dark ? 0.07 : 0.05),
                                ]),
                                startPoint: CGPoint(x: tipX, y: tipY),
                                endPoint: CGPoint(x: targetX, y: targetY)
                            )
                        )
                    }
                    .blendMode(.screen)
                    .allowsHitTesting(false)

                    RadialGradient(
                        colors: [
                            Color(.sRGB, red: 1.0, green: 0.86, blue: 0.52, opacity: dark ? 0.42 : 0.32),
                            Color(.sRGB, red: 1.0, green: 0.78, blue: 0.38, opacity: dark ? 0.14 : 0.10),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 4,
                        endRadius: 72
                    )
                    .frame(width: 144, height: 144)
                    .position(x: targetX, y: targetY)
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                    .animation(reduceMotion ? nil : Animation.spring(duration: 0.34, bounce: 0.10), value: activeIdx)
                }

                // Tactile Stratum Pins anchored to the 5 sculpted paper ledges
                ForEach(Array(strata.enumerated()), id: \.element.id) { idx, item in
                    let uv = ledges[idx % ledges.count]
                    let bx = baseRect.minX + baseRect.width * uv.x
                    let by = baseRect.minY + baseRect.height * uv.y
                    let px = min(W - 68, max(reservedLeft + 68, coreX + (bx - coreX) * zoom))
                    let py = min(H - 26, max(26, coreY + (by - coreY) * zoom))
                    let isHighlighted = (activeIndex == idx) || (item.selected > 0)
                    let swatch = Self.mineralColor(rank: idx, dark: dark)

                    Button {
                        if let onSelectStratum {
                            onSelectStratum(item.id)
                        } else {
                            onTapCore?()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(swatch)
                                .frame(width: 7, height: 7)
                            Text(Self.shortPinTitle(item.title))
                                .font(.system(size: 10.5, weight: .bold))
                                .lineLimit(1)
                            if !item.detail.isEmpty {
                                Text(verbatim: "·")
                                    .font(.system(size: 10, weight: .regular))
                                    .opacity(0.65)
                                Text(item.detail)
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .foregroundStyle(
                            isHighlighted
                                ? Color(.sRGB, red: 0.11, green: 0.10, blue: 0.08, opacity: 1)
                                : Color.white.opacity(0.92)
                        )
                        .background {
                            Capsule(style: .continuous)
                                .fill(
                                    isHighlighted
                                        ? Color(.sRGB, red: 0.99, green: 0.96, blue: 0.89, opacity: 0.97)
                                        : Color(.sRGB, red: 0.09, green: 0.10, blue: 0.11, opacity: dark ? 0.76 : 0.70)
                                )
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            isHighlighted
                                                ? Color(.sRGB, red: 0.88, green: 0.65, blue: 0.28, opacity: 0.9)
                                                : Color.white.opacity(0.18),
                                            lineWidth: 1
                                        )
                                }
                                .shadow(
                                    color: isHighlighted
                                        ? Color(.sRGB, red: 1.0, green: 0.78, blue: 0.36, opacity: 0.42)
                                        : Color.black.opacity(0.28),
                                    radius: isHighlighted ? 10 : 6,
                                    y: 2
                                )
                        }
                        .scaleEffect(isHighlighted && !reduceMotion ? 1.07 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .help(item.detail.isEmpty ? item.title : "\(item.title) — \(item.detail)")
                    .onHover { inside in
                        if inside {
                            localHoveredID = item.id
                            onHoverStratum?(item.id)
                        } else if localHoveredID == item.id {
                            localHoveredID = nil
                            onHoverStratum?(nil)
                        }
                    }
                    .position(x: px, y: py)
                    .animation(reduceMotion ? nil : Animation.spring(duration: 0.38, bounce: 0.10), value: isHighlighted)
                    .animation(reduceMotion ? nil : Animation.spring(duration: 0.56, bounce: 0.08), value: drillDepth)
                }

                // Expedition depth & 1-click surface ascent badge when drilled into subfolders
                if drillDepth > 0 {
                    Button {
                        onAscend?()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.up.left")
                                .font(.system(size: 10, weight: .bold))
                            if let currentFolderName, !currentFolderName.isEmpty {
                                Text(verbatim: currentFolderName)
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                            }
                            Text(verbatim: "L\(drillDepth)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.white.opacity(0.16), in: Capsule())
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(Color.white.opacity(0.92))
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color(.sRGB, red: 0.10, green: 0.11, blue: 0.12, opacity: 0.78))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                                }
                                .shadow(color: .black.opacity(0.24), radius: 6, y: 2)
                        )
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 16)
                    .padding(.trailing, 18)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }
            }
            .frame(width: W, height: H)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                onTapCore?()
            }
            .onAppear {
                updateScanAnimation()
            }
            .onChange(of: isScanning) { _, _ in
                updateScanAnimation()
            }
        }
    }

    private func updateScanAnimation() {
        guard !reduceMotion else {
            scanPulse = false
            return
        }
        if isScanning {
            withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                scanPulse = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.25)) {
                scanPulse = false
            }
        }
    }

    private static func shortPinTitle(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 16 else { return trimmed }
        return String(trimmed.prefix(15)) + "…"
    }
}

/// Knolling Parcel Cutting Mat stage for `Apps` & `Clean Up`.
public struct CottonKnollingStage: View {
    public let parcels: [SceneItem]
    public var onToggleParcel: ((String) -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(parcels: [SceneItem], onToggleParcel: ((String) -> Void)? = nil) {
        self.parcels = Array(parcels.prefix(4))
        self.onToggleParcel = onToggleParcel
    }

    private static let lightAnchors: [UnitPoint] = [
        UnitPoint(x: 0.625, y: 0.63),
        UnitPoint(x: 0.60, y: 0.34),
        UnitPoint(x: 0.82, y: 0.33),
        UnitPoint(x: 0.85, y: 0.72),
    ]
    private static let darkAnchors: [UnitPoint] = [
        UnitPoint(x: 0.645, y: 0.59),
        UnitPoint(x: 0.61, y: 0.35),
        UnitPoint(x: 0.81, y: 0.34),
        UnitPoint(x: 0.85, y: 0.68),
    ]

    public var body: some View {
        let dark = scheme == .dark
        let anchors = dark ? Self.darkAnchors : Self.lightAnchors

        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)
            let rect = CottonSeamlessBackdrop.artRect(
                plate: .knolling,
                dark: dark,
                in: geo.size,
                reservedLeftWidth: reservedLeft
            )

            ZStack {
                CottonSeamlessBackdrop(plate: .knolling, reservedLeftWidth: reservedLeft)

                ForEach(Array(parcels.enumerated()), id: \.element.id) { idx, item in
                    let pt = anchors[idx % anchors.count]
                    let isSelected = item.selected > 0
                    let px = min(W - 44, max(reservedLeft + 44, rect.minX + rect.width * pt.x))
                    let py = min(H - 22, max(22, rect.minY + rect.height * pt.y))
                    Button {
                        onToggleParcel?(item.id)
                    } label: {
                        HStack(spacing: 4) {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .black))
                            }
                            Text(item.detail.isEmpty ? item.title : item.detail)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .foregroundStyle(
                            isSelected
                                ? Color(.sRGB, red: 0.11, green: 0.10, blue: 0.08, opacity: 1)
                                : Color.white.opacity(0.88)
                        )
                        .background(
                            Capsule(style: .continuous)
                                .fill(
                                    isSelected
                                        ? Color(.sRGB, red: 0.98, green: 0.96, blue: 0.92, opacity: 0.95)
                                        : Color.black.opacity(0.50)
                                )
                                .shadow(color: .black.opacity(0.26), radius: 6, y: 2)
                        )
                    }
                    .buttonStyle(.plain)
                    .help(item.title)
                    .position(x: px, y: py)
                }
            }
            .frame(width: W, height: H)
        }
    }
}

/// System Instrument Workbench stage (`Startup`, `Maintenance`, `Tools`).
public struct CottonSystemStage: View {
    public var isActiveGlow: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(isActiveGlow: Bool = false) {
        self.isActiveGlow = isActiveGlow
    }

    public var body: some View {
        let dark = scheme == .dark

        ZStack {
            CottonSeamlessBackdrop(plate: .system, reservedLeftWidth: reservedLeft)

            if isActiveGlow {
                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.80, blue: 0.42, opacity: dark ? 0.26 : 0.16),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.78, y: 0.42),
                    startRadius: 10,
                    endRadius: 220
                )
                .blendMode(.screen)
                .allowsHitTesting(false)
            }
        }
    }
}

/// History Reversible Trash Archive Cubbies stage.
public struct CottonHistoryStage: View {
    public var isRestoring: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(isRestoring: Bool = false) {
        self.isRestoring = isRestoring
    }

    public var body: some View {
        let dark = scheme == .dark

        ZStack {
            CottonSeamlessBackdrop(plate: .history, reservedLeftWidth: reservedLeft)

            if isRestoring {
                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.84, blue: 0.48, opacity: dark ? 0.28 : 0.20),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.80, y: 0.68),
                    startRadius: 10,
                    endRadius: 210
                )
                .blendMode(.screen)
                .allowsHitTesting(false)
            }
        }
    }
}

/// Narrow Right-Edge Vertical Torn Margin stage when `SlidingCottonSheet` expands a table to 74%.
public struct CottonMarginStage: View {
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init() {}

    public var body: some View {
        CottonSeamlessBackdrop(plate: .margin, reservedLeftWidth: reservedLeft)
    }
}

// MARK: - Shared Stage Value Types & Menu Bar Companion Header

/// Clickable hotspots on the Overview studio stage.
public enum OfficePart: Sendable {
    case cpu, memory, disk, roly
}

/// Companion mood state used by the Menu Bar and Welcome header.
public enum RolyPose: String, CaseIterable, Sendable {
    case idle, working, cleaning, celebrating, discovering, resting, curious, worried, curled
}

/// Module identifier token used by page strips.
public enum ArtObject: String, CaseIterable, Sendable {
    case dustBall, box, drawer, ledger, windUpKey, alarmClock, parcel, oilCan, toolbox
}

/// Real data item projected onto interactive studio parcel/update pins.
public struct SceneItem: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    /// Relative size from 0 to 1.
    public let weight: Double
    /// Selection fraction: 0 is untouched, 1 is selected.
    public let selected: Double
    public let extra: Double

    public init(
        id: String,
        title: String,
        detail: String = "",
        weight: Double = 0.5,
        selected: Double = 0,
        extra: Double = 0
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.weight = min(max(weight, 0), 1)
        self.selected = min(max(selected, 0), 1)
        self.extra = min(max(extra, 0), 1)
    }
}

/// Compact 3-ply torn cotton corner peel header for the Menu Bar Companion HUD and Welcome sheet.
public struct MenuBarCompanionHeader<Content: View>: View {
    let pose: RolyPose
    @ViewBuilder let content: Content

    public init(pose: RolyPose, @ViewBuilder content: () -> Content) {
        self.pose = pose
        self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            CottonCornerPeelView(thermalFraction: pose == .worried ? 0.85 : 0.25)

            HStack(spacing: 10) {
                content
            }
            .padding(.leading, 16)
            .padding(.trailing, 152)
            .padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity, minHeight: 96)
    }
}
