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
    /// `knolling` with the parcel open and empty, and open and filled. Everything else lines up with it.
    case knollingOpen = "knolling-open"
    case knollingFull = "knolling-full"
    case system
    case history
    case margin
    case corner

    /// Fraction of the plate's leading width that is pure uninterrupted paper margin.
    public var cleanLeadingFraction: CGFloat {
        switch self {
        case .overview: 0.54
        case .cenote: 0.20
        case .knolling, .knollingOpen, .knollingFull: 0.18
        case .system: 0.54
        case .history: 0.52
        case .margin: 0.46
        case .corner: 0.30
        }
    }

    /// A scene in the middle of the paper, with paper all around it.
    var isIsland: Bool { [.cenote, .knolling, .knollingOpen, .knollingFull].contains(self) }

    /// Fraction from the plate's left edge where the visible tear / masking tape begins.
    public var tearStartFraction: CGFloat {
        switch self {
        case .overview: 0.61
        case .cenote: 0.26
        case .knolling, .knollingOpen, .knollingFull: 0.22
        case .system: 0.60
        case .history: 0.58
        case .margin: 0.56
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

    /// Computes the destination frame of `plate` inside `size` so the left torn edge NEVER collides
    /// with `reservedLeftWidth` at any window aspect ratio, while keeping Roly unclipped on the right.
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
        let isIsland = plate.isIsland
        let isAlcove = (plate == .overview || plate == .system || plate == .history)

        // 1. Floating island sculptures (Cenote, Knolling):
        if isIsland {
            let sceneSpan = max(0.35, 1.0 - plate.tearStartFraction + 0.04)
            if reservedLeftWidth > 0 {
                let availRightW = max(180, W - reservedLeftWidth)
                let fitDrawW = ceil(availRightW / sceneSpan)
                let baseDrawW = min(ceil(H * imgAspect), fitDrawW)
                let drawW = ceil(baseDrawW * scale)
                let drawH = ceil(drawW / imgAspect)
                let drawY = floor((H - drawH) * 0.5)
                let artMinX = floor(W - drawW)
                return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
            } else {
                // Stacked header mode (e.g. narrow Apps pane): center the island sculpture horizontally.
                let fitDrawW = min(ceil(H * imgAspect), ceil(W / sceneSpan))
                let drawW = ceil(fitDrawW * scale)
                let drawH = ceil(drawW / imgAspect)
                let drawY = floor((H - drawH) * 0.5)
                // Visual center of island sits around (tearStartFraction + 1) / 2 along the plate's width.
                let visualCenterU = (plate.tearStartFraction + 1.0) * 0.5
                let artMinX = floor(W * 0.5 - drawW * visualCenterU)
                return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
            }
        }

        // 2. Bottom-right corner alcoves (Overview, System, History):
        // Both top and left borders are pure seamless master paper, so scaling by min(H, availRightW / span)
        // and anchoring flush to the bottom-right guarantees ZERO text overlap at ANY aspect ratio (even tall/square!).
        if isAlcove {
            let availRightW = reservedLeftWidth > 0
                ? max(180, W - reservedLeftWidth + 14)
                : W
            let sceneSpan = max(0.32, 1.0 - plate.tearStartFraction)
            let fitDrawW = ceil(availRightW / sceneSpan)
            let maxHeightDrawW = ceil(H * imgAspect)
            let drawW = ceil(min(maxHeightDrawW, fitDrawW) * scale)
            let drawH = ceil(drawW / imgAspect)
            let artMinX = floor(W - drawW)
            let drawY = floor(H - drawH)
            return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
        }

        // 3. Full-height trailing torn margin (`.margin`):
        // Guarantee the torn edge + masking tape strictly stay at or right of `reservedLeftWidth` at every height.
        if plate == .margin {
            let drawH = H * scale
            let drawW = ceil(drawH * imgAspect)
            let drawY = (H - drawH) * 0.5
            let defaultMinX = W - drawW
            let minXForClearance = reservedLeftWidth > 0
                ? reservedLeftWidth - drawW * plate.tearStartFraction
                : defaultMinX
            let artMinX = floor(max(defaultMinX, minXForClearance))
            return CGRect(x: artMinX, y: drawY, width: drawW, height: drawH)
        }

        // 4. Compact corner peel (`.corner` for MenuBar & Welcome headers):
        let drawH = H * scale
        let drawW = ceil(drawH * imgAspect)
        let drawY = (H - drawH) * 0.5
        let defaultMinX = W - drawW
        let tearXAtDefault = defaultMinX + drawW * plate.tearStartFraction
        let pushRight = max(0, reservedLeftWidth - tearXAtDefault)
        let artMinX = floor(defaultMinX + min(pushRight, drawW * 0.22))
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
                    // The paper under the cut-out scenes is lit darker than the sheet. A longer fade, still
                    // inside their empty margin, keeps the plate from showing as a box.
                    let edgeFeather = plate.isIsland ? drawH * 0.1 : feather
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
                    if plate.isIsland {
                        // The tape on the packing table comes closer to the edge than the well does.
                        let width = drawW * (plate == .cenote ? 0.1 : 0.04)
                        let rightFade = CGRect(x: rect.maxX - width, y: drawY - 1, width: width + 1, height: drawH + 2)
                        layer.fill(
                            Path(rightFade),
                            with: .linearGradient(
                                Gradient(colors: [.white.opacity(0), .white]),
                                startPoint: CGPoint(x: rightFade.minX, y: rightFade.midY),
                                endPoint: CGPoint(x: rightFade.maxX, y: rightFade.midY)
                            )
                        )
                    }
                    if drawY > 0 {
                        let topFade = CGRect(x: artMinX - 1, y: drawY - 1, width: drawW + 2, height: edgeFeather)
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
                        let botFade = CGRect(x: artMinX - 1, y: rect.maxY - edgeFeather + 1, width: drawW + 2, height: edgeFeather)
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
    /// What waits on the other pages, as labels on the parcels and on the box of papers.
    let labels: [OfficePart: SceneItem]
    @State private var highlighted: String?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        cpuPercent: Double,
        memoryPercent: Double,
        diskPercent: Double,
        labels: [OfficePart: SceneItem] = [:],
        onSelectPart: ((OfficePart) -> Void)? = nil
    ) {
        self.cpuPercent = min(max(cpuPercent, 0), 100)
        self.memoryPercent = min(max(memoryPercent, 0), 100)
        self.diskPercent = min(max(diskPercent, 0), 100)
        self.labels = labels
        self.onSelectPart = onSelectPart
    }

    private static func anchor(of part: OfficePart, dark: Bool) -> UnitPoint? {
        switch part {
        case .parcels: dark ? UnitPoint(x: 0.76, y: 0.91) : UnitPoint(x: 0.79, y: 0.88)
        case .papers: dark ? UnitPoint(x: 0.71, y: 0.79) : UnitPoint(x: 0.95, y: 0.80)
        case .cpu, .memory, .disk, .roly: nil
        }
    }

    public var body: some View {
        let dark = scheme == .dark
        let cpuFrac = cpuPercent / 100.0

        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)
            let rect = CottonSeamlessBackdrop.artRect(
                plate: .overview,
                dark: dark,
                in: geo.size,
                reservedLeftWidth: reservedLeft
            )
            let lampUV = dark ? UnitPoint(x: 0.79, y: 0.65) : UnitPoint(x: 0.80, y: 0.59)
            let lampX = rect.minX + rect.width * lampUV.x
            let lampY = rect.minY + rect.height * lampUV.y
            let lampAlpha = dark ? (0.08 + cpuFrac * 0.34) : (0.03 + cpuFrac * 0.14)
            let lampRadius = min(rect.width, rect.height) * CGFloat(0.18 + cpuFrac * 0.16)

            ZStack {
                CottonSeamlessBackdrop(plate: .overview, reservedLeftWidth: reservedLeft)

                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.76, blue: 0.36, opacity: lampAlpha),
                        Color(.sRGB, red: 0.92, green: 0.48, blue: 0.20, opacity: lampAlpha * 0.35),
                        .clear,
                    ],
                    center: .center,
                    startRadius: 8,
                    endRadius: max(42, lampRadius)
                )
                .frame(width: lampRadius * 2, height: lampRadius * 2)
                .position(x: lampX, y: lampY)
                .blendMode(.screen)
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: Int(cpuPercent / 4))

                if let onSelectPart {
                    let stageX = max(reservedLeft + 12, rect.minX + rect.width * 0.65)
                    let stageW = max(60, W - stageX - 12)
                    Button { onSelectPart(.roly) } label: {
                        Color.clear.frame(width: stageW, height: rect.height * 0.36).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(x: stageX + stageW * 0.5, y: rect.minY + rect.height * 0.62)
                    .accessibilityHidden(true)

                    Button { onSelectPart(.memory) } label: {
                        Color.clear.frame(width: stageW, height: rect.height * 0.22).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(x: stageX + stageW * 0.5, y: rect.minY + rect.height * 0.89)
                    .accessibilityHidden(true)

                    SceneLabels(
                        labels: [OfficePart.papers, .parcels].compactMap { part in
                            guard let item = labels[part], let anchor = Self.anchor(of: part, dark: dark) else { return nil }
                            return SceneLabel(item: item, anchor: anchor) { onSelectPart(part) }
                        },
                        rect: rect,
                        highlighted: $highlighted
                    )
                }
            }
            .frame(width: W, height: H)
        }
    }
}

/// Sculpted 7-Layer Paper Cenote stage for `Disk Usage`.
/// 7-Layer Sculpted Torn-Paper Cenote Well stage for `Disk Usage`.
/// Keeps the hand-painted torn-paper sculpture completely uncluttered while driving the subterranean
/// core lantern organically from real disk fullness, active scan breathing, and hovered folder byte weight.
public struct CottonCenoteStage: View {
    public let usedFraction: Double
    public let focusWeight: Double?
    public let isScanning: Bool
    public var onTapCore: (() -> Void)?
    /// The largest folders, with their rank in the map, which decides the colour.
    let layers: [(rank: Int, item: SceneItem)]
    @Binding var highlighted: String?
    let onOpenLayer: ((String) -> Void)?

    @State private var scanPulse = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        usedFraction: Double,
        focusWeight: Double? = nil,
        isScanning: Bool = false,
        layers: [(rank: Int, item: SceneItem)] = [],
        highlighted: Binding<String?> = .constant(nil),
        onOpenLayer: ((String) -> Void)? = nil,
        onTapCore: (() -> Void)? = nil
    ) {
        self.usedFraction = min(max(usedFraction, 0), 1)
        self.focusWeight = focusWeight.map { min(max($0, 0), 1) }
        self.isScanning = isScanning
        self.onTapCore = onTapCore
        self.layers = layers
        self._highlighted = highlighted
        self.onOpenLayer = onOpenLayer
    }

    /// Around the well, clear of Roly and the light in both drawings.
    private static let layerAnchors = [
        UnitPoint(x: 0.44, y: 0.22), UnitPoint(x: 0.40, y: 0.42), UnitPoint(x: 0.42, y: 0.62),
        UnitPoint(x: 0.76, y: 0.68), UnitPoint(x: 0.62, y: 0.82),
    ]

    /// 6-tone archival mineral palette cycling cleanly across Treemap tiles and List rank indicators.
    public static func mineralColor(rank: Int, dark: Bool) -> Color {
        switch ((rank % 6) + 6) % 6 {
        case 0: // Warm Ochre
            return dark
                ? Color(.sRGB, red: 0.80, green: 0.56, blue: 0.27, opacity: 1)
                : Color(.sRGB, red: 0.72, green: 0.47, blue: 0.19, opacity: 1)
        case 1: // Prussian Teal
            return dark
                ? Color(.sRGB, red: 0.26, green: 0.55, blue: 0.60, opacity: 1)
                : Color(.sRGB, red: 0.16, green: 0.42, blue: 0.47, opacity: 1)
        case 2: // Slate Cobalt
            return dark
                ? Color(.sRGB, red: 0.37, green: 0.51, blue: 0.69, opacity: 1)
                : Color(.sRGB, red: 0.25, green: 0.38, blue: 0.55, opacity: 1)
        case 3: // Mineral Sage
            return dark
                ? Color(.sRGB, red: 0.35, green: 0.60, blue: 0.49, opacity: 1)
                : Color(.sRGB, red: 0.23, green: 0.46, blue: 0.36, opacity: 1)
        case 4: // Terracotta Clay
            return dark
                ? Color(.sRGB, red: 0.71, green: 0.44, blue: 0.35, opacity: 1)
                : Color(.sRGB, red: 0.60, green: 0.34, blue: 0.26, opacity: 1)
        default: // Muted Plum Umber
            return dark
                ? Color(.sRGB, red: 0.55, green: 0.43, blue: 0.58, opacity: 1)
                : Color(.sRGB, red: 0.45, green: 0.33, blue: 0.48, opacity: 1)
        }
    }

    public var body: some View {
        let dark = scheme == .dark
        let coreUV = dark ? UnitPoint(x: 0.595, y: 0.675) : UnitPoint(x: 0.625, y: 0.680)
        let focusBoost = focusWeight.map { 0.18 + $0 * 0.55 } ?? 0.0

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
            let pulseMul: CGFloat = (isScanning && !reduceMotion && scanPulse) ? 1.26 : 1.0
            let glowRadius = min(W, baseRect.height) * CGFloat(0.15 + usedFraction * 0.12 + focusBoost * 0.14) * pulseMul
            let baseOpacity = (dark ? 0.38 : 0.26) * max(0.38, usedFraction)
            let activeOpacity = min(0.82, baseOpacity + focusBoost * (dark ? 0.36 : 0.26)) * (isScanning && scanPulse ? 1.22 : 1.0)

            ZStack {
                CottonSeamlessBackdrop(plate: .cenote, reservedLeftWidth: reservedLeft, scale: 1.0)

                RadialGradient(
                    colors: [
                        Color(.sRGB, red: 1.0, green: 0.79, blue: 0.40, opacity: activeOpacity),
                        Color(.sRGB, red: 1.0, green: 0.68, blue: 0.28, opacity: activeOpacity * 0.32),
                        .clear,
                    ],
                    center: .center,
                    startRadius: 3,
                    endRadius: max(36, glowRadius)
                )
                .frame(width: glowRadius * 2, height: glowRadius * 2)
                .position(x: coreX, y: coreY)
                .blendMode(.screen)
                .allowsHitTesting(false)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: focusWeight)

                if let onTapCore {
                    // Only the well itself, so a click beside it does nothing.
                    Color.clear
                        .frame(width: baseRect.width * 0.5, height: baseRect.width * 0.5)
                        .contentShape(Circle())
                        .onTapGesture(perform: onTapCore)
                        .position(x: baseRect.minX + baseRect.width * 0.61, y: baseRect.midY)
                }

                ForEach(Array(zip(Self.layerAnchors, layers)), id: \.1.item.id) { anchor, folder in
                    layer(folder.item, rank: folder.rank)
                        .position(
                            x: min(W - 60, max(reservedLeft + 60, baseRect.minX + baseRect.width * anchor.x)),
                            y: min(H - 22, max(22, baseRect.minY + baseRect.height * anchor.y))
                        )
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .animation(.easeOut(duration: reduceMotion ? 0.15 : 0.3), value: layers.map(\.item.id))
            .frame(width: W, height: H)
            .onAppear {
                updateScanAnimation()
            }
            .onChange(of: isScanning) { _, _ in
                updateScanAnimation()
            }
        }
    }

    private func layer(_ item: SceneItem, rank: Int) -> some View {
        Button { onOpenLayer?(item.id) } label: {
            SceneTag(item: item, isHighlighted: highlighted == item.id, dot: Self.mineralColor(rank: rank, dark: true))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { isInside in
            if isInside { highlighted = item.id } else if highlighted == item.id { highlighted = nil }
        }
    }

    private func updateScanAnimation() {
        guard !reduceMotion else {
            scanPulse = false
            return
        }
        if isScanning {
            withAnimation(.easeInOut(duration: 1.45).repeatForever(autoreverses: true)) {
                scanPulse = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.25)) {
                scanPulse = false
            }
        }
    }
}

/// The packing scene for pages whose items have no fixed object on the mat, such as apps:
/// up to four of them are laid out in order.
public struct CottonKnollingStage: View {
    private static let spots: [CottonPackingStage.Spot] = [.cards, .lowerScroll, .gear, .upperScroll]

    let parcels: [CottonPackingStage.Spot: SceneItem]
    let box: PackingBox
    let boxLabel: SceneItem?
    let isPacking: Bool
    let onToggleParcel: ((String) -> Void)?
    @State private var highlighted: CottonPackingStage.Spot?

    public init(
        parcels: [SceneItem],
        box: PackingBox = .closed,
        boxLabel: SceneItem? = nil,
        isPacking: Bool = false,
        onToggleParcel: ((String) -> Void)? = nil
    ) {
        self.parcels = Dictionary(uniqueKeysWithValues: zip(Self.spots, parcels))
        self.box = box
        self.boxLabel = boxLabel
        self.isPacking = isPacking
        self.onToggleParcel = onToggleParcel
    }

    public var body: some View {
        CottonPackingStage(
            box: box,
            boxLabel: boxLabel,
            items: parcels,
            isPacking: isPacking,
            highlighted: $highlighted,
            onToggle: onToggleParcel.map { toggle in { spot in if let item = parcels[spot] { toggle(item.id) } } }
        )
    }
}

/// System Instrument Workbench stage (`Startup`, `Maintenance`, `Tools`).
public struct CottonSystemStage: View {
    let isActiveGlow: Bool
    /// What the switches, the dial and the cup stand for.
    let labels: [SystemPart: SceneItem]
    let onSelect: (SystemPart) -> Void
    @State private var highlighted: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        isActiveGlow: Bool = false,
        labels: [SystemPart: SceneItem] = [:],
        onSelect: @escaping (SystemPart) -> Void = { _ in }
    ) {
        self.isActiveGlow = isActiveGlow
        self.labels = labels
        self.onSelect = onSelect
    }

    private static func anchor(of part: SystemPart, dark: Bool) -> UnitPoint {
        switch part {
        case .switches: dark ? UnitPoint(x: 0.80, y: 0.575) : UnitPoint(x: 0.70, y: 0.86)
        case .dial: dark ? UnitPoint(x: 0.735, y: 0.77) : UnitPoint(x: 0.885, y: 0.645)
        case .cup: dark ? UnitPoint(x: 0.78, y: 0.93) : UnitPoint(x: 0.93, y: 0.78)
        }
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let rect = CottonSeamlessBackdrop.artRect(
                plate: .system,
                dark: dark,
                in: geo.size,
                reservedLeftWidth: reservedLeft
            )
            let glowR = max(60, min(rect.width, rect.height) * 0.24)

            ZStack {
                CottonSeamlessBackdrop(plate: .system, reservedLeftWidth: reservedLeft)

                if isActiveGlow {
                    RadialGradient(
                        colors: [
                            Color(.sRGB, red: 1.0, green: 0.80, blue: 0.42, opacity: dark ? 0.26 : 0.16),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: glowR
                    )
                    .frame(width: glowR * 2, height: glowR * 2)
                    .position(x: rect.minX + rect.width * 0.80, y: rect.minY + rect.height * 0.56)
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                }

                SceneLabels(
                    labels: SystemPart.allCases.compactMap { part in
                        labels[part].map { SceneLabel(item: $0, anchor: Self.anchor(of: part, dark: dark)) { onSelect(part) } }
                    },
                    rect: rect,
                    highlighted: $highlighted
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// History Reversible Trash Archive Cubbies stage.
public struct CottonHistoryStage: View {
    let isRestoring: Bool
    /// The newest moves first: one on the desk, the others on the shelf.
    let parcels: [SceneItem]
    @Binding var highlighted: String?
    let onSelect: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    public init(
        isRestoring: Bool = false,
        parcels: [SceneItem] = [],
        highlighted: Binding<String?> = .constant(nil),
        onSelect: @escaping (String) -> Void = { _ in }
    ) {
        self.isRestoring = isRestoring
        self.parcels = parcels
        self._highlighted = highlighted
        self.onSelect = onSelect
    }

    private static func anchors(dark: Bool) -> [UnitPoint] {
        dark
            ? [UnitPoint(x: 0.735, y: 0.89), UnitPoint(x: 0.805, y: 0.49), UnitPoint(x: 0.90, y: 0.44), UnitPoint(x: 0.71, y: 0.66)]
            : [UnitPoint(x: 0.72, y: 0.90), UnitPoint(x: 0.80, y: 0.48), UnitPoint(x: 0.90, y: 0.42), UnitPoint(x: 0.69, y: 0.66)]
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let rect = CottonSeamlessBackdrop.artRect(
                plate: .history,
                dark: dark,
                in: geo.size,
                reservedLeftWidth: reservedLeft
            )
            let glowR = max(60, min(rect.width, rect.height) * 0.24)

            ZStack {
                CottonSeamlessBackdrop(plate: .history, reservedLeftWidth: reservedLeft)

                if isRestoring {
                    RadialGradient(
                        colors: [
                            Color(.sRGB, red: 1.0, green: 0.84, blue: 0.48, opacity: dark ? 0.28 : 0.20),
                            .clear,
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: glowR
                    )
                    .frame(width: glowR * 2, height: glowR * 2)
                    .position(x: rect.minX + rect.width * 0.82, y: rect.minY + rect.height * 0.72)
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                }

                SceneLabels(
                    labels: zip(parcels, Self.anchors(dark: dark)).map { parcel, anchor in
                        SceneLabel(item: parcel, anchor: anchor) { onSelect(parcel.id) }
                    },
                    rect: rect,
                    highlighted: $highlighted
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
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

/// The things in the System scene that stand for something on its pages.
public enum SystemPart: CaseIterable, Sendable {
    case switches, dial, cup
}

/// Clickable hotspots on the Overview studio stage.
public enum OfficePart: Sendable {
    case cpu, memory, disk, roly, parcels, papers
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
    /// What a click does, where the label alone does not say it.
    public let hint: String

    public init(
        id: String,
        title: String,
        detail: String = "",
        weight: Double = 0.5,
        selected: Double = 0,
        extra: Double = 0,
        hint: String = ""
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.weight = min(max(weight, 0), 1)
        self.selected = min(max(selected, 0), 1)
        self.extra = min(max(extra, 0), 1)
        self.hint = hint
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
