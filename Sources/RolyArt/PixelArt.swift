// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreGraphics
import ImageIO
import SpriteKit
import SwiftUI

/// Loads pixel-art PNG assets from `Roly_RolyArt.bundle/Pixel/` without using `Bundle.module`
/// (which traps if the bundle is missing). Every lookup returns `nil` safely so views can fall back.
@MainActor
enum PixelArt {
    struct OfficeSpec {
        let image: CGImage
        let paper: Color
        let tearX: CGFloat
    }

    private struct OfficeMeta {
        let paperHex: UInt32
        let tearX: CGFloat
    }

    // Measured with `scripts/pixel-art/slice.swift measure-tear` on the N=3 native PNGs.
    private static let officeMeta: [String: OfficeMeta] = [
        "office-calm-light": OfficeMeta(paperHex: 0xF4ECD4, tearX: 0.3311),
        "office-crowded-light": OfficeMeta(paperHex: 0xECE4D4, tearX: 0.3311),
        "office-hot-light": OfficeMeta(paperHex: 0xECE4D4, tearX: 0.3177),
        "office-stuffed-light": OfficeMeta(paperHex: 0xECE4D4, tearX: 0.3311),
        "office-calm-dark": OfficeMeta(paperHex: 0x1C242C, tearX: 0.3311),
        "office-crowded-dark": OfficeMeta(paperHex: 0x242434, tearX: 0.3289),
        "office-hot-dark": OfficeMeta(paperHex: 0x1C242C, tearX: 0.3289),
        "office-stuffed-dark": OfficeMeta(paperHex: 0x1C242C, tearX: 0.3289),
        "room-office-light": OfficeMeta(paperHex: 0xF4ECD4, tearX: 0.3311),
        "room-office-dark": OfficeMeta(paperHex: 0x141C24, tearX: 0.3311),
    ]

    private final class BundleFinder {}

    private static var bundleSearched = false
    private static var cachedBundleURL: URL?
    private static var imageCache: [String: CGImage] = [:]
    private static var officeCache: [String: CGImage] = [:]
    private static var sliceCache: [String: CGImage] = [:]
    private static var textureCache: [String: SKTexture] = [:]
    private static var missingNames: Set<String> = []
    private static var shadowCache: [String: CGImage] = [:]

    private static func resourceBundleURL() -> URL? {
        if bundleSearched { return cachedBundleURL }
        bundleSearched = true

        let bundleName = "Roly_RolyArt.bundle"
        var candidates: [URL] = []

        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent(bundleName))
        }
        candidates.append(Bundle.main.bundleURL.appendingPathComponent(bundleName))
        if let exec = Bundle.main.executableURL?.resolvingSymlinksInPath() {
            candidates.append(exec.deletingLastPathComponent().appendingPathComponent(bundleName))
        }
        let ownBundle = Bundle(for: BundleFinder.self)
        if let res = ownBundle.resourceURL {
            candidates.append(res.appendingPathComponent(bundleName))
        }
        candidates.append(ownBundle.bundleURL.deletingLastPathComponent().appendingPathComponent(bundleName))
        for b in Bundle.allBundles {
            candidates.append(b.bundleURL.deletingLastPathComponent().appendingPathComponent(bundleName))
        }
        for arg in CommandLine.arguments where arg.hasSuffix(".xctest") {
            candidates.append(URL(fileURLWithPath: arg).deletingLastPathComponent().appendingPathComponent(bundleName))
        }

        for url in candidates {
            let pixelDir = url.appendingPathComponent("Pixel")
            if FileManager.default.fileExists(atPath: pixelDir.path) {
                cachedBundleURL = url
                return url
            }
            let resPixelDir = url.appendingPathComponent("Contents/Resources/Pixel")
            if FileManager.default.fileExists(atPath: resPixelDir.path) {
                cachedBundleURL = url.appendingPathComponent("Contents/Resources")
                return cachedBundleURL
            }
        }
        return nil
    }

    static func image(_ name: String) -> CGImage? {
        if let cached = imageCache[name] { return cached }
        if missingNames.contains(name) { return nil }
        guard let base = resourceBundleURL() else {
            missingNames.insert(name)
            return nil
        }
        let url = base.appendingPathComponent("Pixel").appendingPathComponent("\(name).png")
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            missingNames.insert(name)
            return nil
        }
        imageCache[name] = cg
        return cg
    }

    /// Pre-renders and caches a flat `#CFC6B4` silhouette mask from an asset's alpha channel.
    static func shadowMask(_ name: String) -> CGImage? {
        if let cached = shadowCache[name] { return cached }
        guard let src = image(name) else { return nil }
        let w = src.width, h = src.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: &buf, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
              ) else { return nil }
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in 0..<(w * h) {
            let p = i * 4
            if buf[p + 3] > 0 {
                buf[p] = 0xCF
                buf[p + 1] = 0xC6
                buf[p + 2] = 0xB4
                buf[p + 3] = 255
            } else {
                buf[p] = 0; buf[p + 1] = 0; buf[p + 2] = 0; buf[p + 3] = 0
            }
        }
        guard let mask = ctx.makeImage() else { return nil }
        shadowCache[name] = mask
        return mask
    }

    static func roly(_ pose: RolyPose, dark: Bool) -> CGImage? {
        let base = pose == .rolling ? "roly-resting" : "roly-\(pose.rawValue)"
        if dark, let darkImg = image("\(base)-dark") { return darkImg }
        return image(base)
    }

    /// 2-frame (or 1-frame fallback) `CGImage` sequence for gentle low-frequency SwiftUI `RolyView` animation.
    static func rolyFrames(_ pose: RolyPose, dark: Bool) -> [CGImage] {
        let base = pose == .rolling ? "roly-resting" : "roly-\(pose.rawValue)"
        var out: [CGImage] = []
        if let f1 = namedImage(base, dark: dark) { out.append(f1) }
        switch pose {
        case .idle:
            if let f2 = namedImage("roly-idle-2", dark: dark) { out.append(f2) }
        case .worried:
            if let f2 = namedImage("roly-worried-2", dark: dark) { out.append(f2) }
        case .working:
            if let f2 = namedImage("roly-working-2", dark: dark) { out.append(f2) }
        default:
            break
        }
        return out
    }

    static func spot(_ object: ArtObject) -> CGImage? {
        image("spot-\(object.rawValue)")
    }

    static func icon(_ object: ArtObject) -> CGImage? {
        image("icon-\(object.rawValue)") ?? image("spot-\(object.rawValue)")
    }

    static func spotShadow(_ object: ArtObject) -> CGImage? {
        shadowMask("spot-\(object.rawValue)")
    }

    static func office(_ mood: OfficeMood, dark: Bool) -> OfficeSpec? {
        let prefix: String = switch mood {
        case .calm, .checking, .curious: "office-calm"
        case .crowded: "office-crowded"
        case .hot: "office-hot"
        case .stuffed, .alarmed: "office-stuffed"
        }
        let key = "\(prefix)-\(dark ? "dark" : "light")"
        guard let meta = officeMeta[key], let img = seamlessOfficeImage(key, dark: dark) ?? image(key) else { return nil }
        return OfficeSpec(image: img, paper: Color(hex: meta.paperHex), tearX: meta.tearX)
    }

    static func room(_ room: DioramaRoom, dark: Bool) -> CGImage? {
        let key = "room-\(room.rawValue)-\(dark ? "dark" : "light")"
        if room == .office {
            return seamlessOfficeImage(key, dark: dark) ?? image(key)
        }
        return image(key)
    }

    /// Returns a cached vertical slice (`xStart...xEnd` in normalized `0...1` image width) of a
    /// room backdrop for zero-distortion horizontal bay tiling across wide strips.
    static func roomSlice(_ room: DioramaRoom, dark: Bool, xStart: CGFloat, xEnd: CGFloat) -> CGImage? {
        let lo = max(0, min(1, xStart))
        let hi = max(lo, min(1, xEnd))
        guard hi > lo else { return nil }
        let key = "slice-\(room.rawValue)-\(dark ? "d" : "l")-\(Int((lo * 1000).rounded()))-\(Int((hi * 1000).rounded()))"
        if let cached = sliceCache[key] { return cached }
        guard let src = self.room(room, dark: dark) else { return nil }
        let x0 = Int((CGFloat(src.width) * lo).rounded(.down))
        let x1 = Int((CGFloat(src.width) * hi).rounded(.up))
        let w = max(1, min(src.width - x0, x1 - x0))
        guard let cropped = src.cropping(to: CGRect(x: x0, y: 0, width: w, height: src.height)) else { return nil }
        sliceCache[key] = cropped
        return cropped
    }

    static func officeRoomSpec(dark: Bool) -> OfficeSpec? {
        let key = "room-office-\(dark ? "dark" : "light")"
        guard let meta = officeMeta[key], let img = seamlessOfficeImage(key, dark: dark) ?? image(key) else { return nil }
        return OfficeSpec(image: img, paper: Color(hex: meta.paperHex), tearX: meta.tearX)
    }

    static func cast(_ member: CastMember, dark: Bool) -> CGImage? {
        if dark, let darkImg = image("\(member.rawValue)-dark") { return darkImg }
        return image(member.rawValue)
    }

    static func prop(_ prop: DioramaProp, dark: Bool) -> CGImage? {
        if dark, let darkImg = image("\(prop.rawValue)-dark") { return darkImg }
        return image(prop.rawValue)
    }

    // MARK: - Multi-Frame Sprite Sheet Loaders & Nearest-Neighbor SKTexture Cache

    static func namedImage(_ name: String, dark: Bool) -> CGImage? {
        if dark, let darkImg = image("\(name)-dark") { return darkImg }
        return image(name)
    }

    /// Cached nearest-neighbor `SKTexture` for a named pixel asset (Light or Dark).
    static func texture(_ name: String, dark: Bool) -> SKTexture? {
        let key = dark ? "\(name)-dark" : name
        if let cached = textureCache[key] { return cached }
        guard let cg = namedImage(name, dark: dark) else { return nil }
        let tex = SKTexture(cgImage: cg)
        tex.filteringMode = .nearest
        textureCache[key] = tex
        return tex
    }

    /// Cached nearest-neighbor `SKTexture` for a procedurally drawn tiny pixel sprite (steam puffs, chevrons, fan blades).
    static func proceduralTexture(key: String, width: Int, height: Int, draw: (CGContext, Int, Int) -> Void) -> SKTexture {
        if let cached = textureCache[key] { return cached }
        var buf = [UInt8](repeating: 0, count: width * height * 4)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(
            data: &buf, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4, space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        )!
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        draw(ctx, width, height)
        let tex = SKTexture(cgImage: ctx.makeImage()!)
        tex.filteringMode = .nearest
        textureCache[key] = tex
        return tex
    }

    /// Roly's 4-frame multi-leg walk cycle (`roly-walk-1..4`, facing left by default).
    static func rolyWalkTextures(dark: Bool) -> [SKTexture] {
        (1...4).compactMap { texture("roly-walk-\($0)", dark: dark) }
    }

    /// Roly's 4-frame lossless 90° curled pill-bug rolling cycle (`roly-roll-1..4`).
    static func rolyRollTextures(dark: Bool) -> [SKTexture] {
        (1...4).compactMap { texture("roly-roll-\($0)", dark: dark) }
    }

    /// Expressive 2-frame (or 1-frame fallback) pixel textures for any `RolyPose`.
    static func rolyPoseTextures(_ pose: RolyPose, dark: Bool) -> [SKTexture] {
        let base = pose == .rolling ? "roly-resting" : "roly-\(pose.rawValue)"
        var out: [SKTexture] = []
        if let t1 = texture(base, dark: dark) { out.append(t1) }
        switch pose {
        case .idle:
            if let t2 = texture("roly-idle-2", dark: dark) { out.append(t2) }
        case .worried:
            if let t2 = texture("roly-worried-2", dark: dark) { out.append(t2) }
        case .working:
            if let t2 = texture("roly-working-2", dark: dark) { out.append(t2) }
        default:
            break
        }
        return out
    }

    /// Multi-frame pixel textures for supporting cast & critters (`Hal` 3-frame wave, `Volt` 2-frame calm/alarmed, `Ottilie` 2-frame, critters 2-frame).
    static func castTextures(_ member: CastMember, dark: Bool) -> [SKTexture] {
        var out: [SKTexture] = []
        if let t1 = texture(member.rawValue, dark: dark) { out.append(t1) }
        switch member {
        case .halIdle:
            if let t2 = texture("cast-hal-idle-2", dark: dark) { out.append(t2) }
        case .halWaving:
            if let t2 = texture("cast-hal-wave-2", dark: dark) { out.append(t2) }
            if let t3 = texture("cast-hal-wave-3", dark: dark) { out.append(t3) }
            if let t2 = texture("cast-hal-wave-2", dark: dark) { out.append(t2) }
        case .voltCalm:
            if let t2 = texture("cast-volt-calm-2", dark: dark) { out.append(t2) }
        case .voltAlarmed:
            if let t2 = texture("cast-volt-alarmed-2", dark: dark) { out.append(t2) }
        case .ottilieIdle:
            if let t2 = texture("cast-ottilie-idle-2", dark: dark) { out.append(t2) }
        case .ottilieSearching:
            if let t2 = texture("cast-ottilie-search-2", dark: dark) { out.append(t2) }
        case .critterFuzz:
            if let t2 = texture("critter-fuzz-2", dark: dark) { out.append(t2) }
        case .critterScrap:
            if let t2 = texture("critter-scrap-2", dark: dark) { out.append(t2) }
        case .critterCrumb:
            if let t2 = texture("critter-crumb-2", dark: dark) { out.append(t2) }
        }
        return out
    }

    /// 2-frame crisp pixel waving terracotta flag (`prop-flag-terracotta` ↔ `prop-flag-wave-2`).
    static func flagTextures(dark: Bool) -> [SKTexture] {
        [
            texture("prop-flag-terracotta", dark: dark),
            texture("prop-flag-wave-2", dark: dark),
        ].compactMap { $0 }
    }

    /// Strips the baked-in left paper margin up to each row's jagged torn edge so `OfficeScene`
    /// melts directly onto warm charcoal (`#191816`) or warm newsprint (`#E8E1D3`) with zero seam.
    private static func seamlessOfficeImage(_ name: String, dark: Bool) -> CGImage? {
        if let cached = officeCache[name] { return cached }
        guard let src = image(name) else { return nil }
        let w = src.width, h = src.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: &buf, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
              ) else { return nil }
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: w, height: h))

        let scanLimit = min(w, Int(Double(w) * 0.47))
        for y in 0..<h {
            var edge = -1
            for x in 0..<scanLimit {
                let p = (y * w + x) * 4
                let r = Int(buf[p]), g = Int(buf[p + 1]), b = Int(buf[p + 2])
                let isPaper: Bool = dark
                    ? (r <= 56 && g <= 60 && b <= 74 && r <= b + 4)
                    : (r >= 192 && g >= 180 && b >= 158 && r >= b && (r - b) <= 46)
                if isPaper {
                    buf[p] = 0; buf[p + 1] = 0; buf[p + 2] = 0; buf[p + 3] = 0
                    edge = x
                } else {
                    break
                }
            }
            if dark, edge >= 0 {
                // Warm the cool-slate fibrous torn-paper rim so it sits naturally on warm charcoal.
                let rimEnd = min(w, edge + 6)
                for x in (edge + 1)..<rimEnd {
                    let p = (y * w + x) * 4
                    let r = Int(buf[p]), g = Int(buf[p + 1]), b = Int(buf[p + 2])
                    if b > r + 4 && r >= 44 && b <= 170 {
                        let luma = (r * 30 + g * 59 + b * 11) / 100
                        buf[p] = UInt8(clamping: luma + 4)
                        buf[p + 1] = UInt8(clamping: luma)
                        buf[p + 2] = UInt8(clamping: luma - 6)
                    }
                }
            }
        }
        guard let masked = ctx.makeImage() else { return nil }
        officeCache[name] = masked
        return masked
    }
}

/// Renders a pixel-art `CGImage` at the largest integer pixel scale that fits its proposed box,
/// aligned to the bottom centre. Falls back to high-quality fit scaling when `k < 1`.
struct PixelSprite: View {
    let image: CGImage
    var shadow: CGImage? = nil
    var rotationQuarterTurns: Int = 0
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            let wpx = geo.size.width * displayScale
            let hpx = geo.size.height * displayScale
            let iw = CGFloat(image.width)
            let ih = CGFloat(image.height)
            let k = floor(min(wpx / iw, hpx / ih))

            ZStack(alignment: .bottom) {
                if k >= 1 {
                    let ptW = (iw * k) / displayScale
                    let ptH = (ih * k) / displayScale
                    let step = k / displayScale
                    ZStack {
                        if let shadow {
                            Image(decorative: shadow, scale: displayScale)
                                .resizable()
                                .interpolation(.none)
                                .offset(x: step, y: step)
                        }
                        Image(decorative: image, scale: displayScale)
                            .resizable()
                            .interpolation(.none)
                    }
                    .frame(width: ptW, height: ptH)
                    .rotationEffect(.degrees(Double(rotationQuarterTurns % 4) * 90))
                } else {
                    ZStack {
                        if let shadow {
                            Image(decorative: shadow, scale: displayScale)
                                .resizable()
                                .interpolation(.high)
                                .offset(x: 1, y: 1)
                        }
                        Image(decorative: image, scale: displayScale)
                            .resizable()
                            .interpolation(.high)
                    }
                    .aspectRatio(iw / ih, contentMode: .fit)
                    .rotationEffect(.degrees(Double(rotationQuarterTurns % 4) * 90))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
    }
}

/// Full-bleed pixel-art Overview hero with seamless measured paper fill,
/// Field-Notes stationery dot-grid, and per-mood tactile marks on the left paper area.
struct PixelOffice: View {
    let spec: PixelArt.OfficeSpec
    let mood: OfficeMood
    let reserve: CGFloat
    let dark: Bool
    var paperOverride: Color? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let basePaper = paperOverride ?? spec.paper
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let iw = CGFloat(spec.image.width)
            let ih = CGFloat(spec.image.height)
            let paperMin = reserve

            // Fix the visible height band (~56% of the 447×251 source) so the room never zooms in
            // on wide/fullscreen windows. Always right-align the workshop while keeping the tear
            // safely right of `reserve`.
            let visibleHeightFraction: CGFloat = 0.58
            let minDrawHForWidth = max(H, (W - paperMin) / (1 - spec.tearX) * ih / iw)
            let targetDrawH = min(max(H / visibleHeightFraction, H), minDrawHForWidth)
            let drawH = targetDrawH
            let drawW = drawH * iw / ih
            let x0 = max(paperMin - spec.tearX * drawW, W - drawW)
            let y0 = -(drawH - H) * 0.88

            ZStack(alignment: .topLeading) {
                basePaper
                    .frame(width: W, height: H)
                Image(decorative: spec.image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: drawW, height: drawH)
                    .offset(x: x0, y: y0)
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
            .id(mood)
            .transition(.opacity)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: mood)
        }
        .accessibilityHidden(true)
    }
}

/// Compact pixel-art icon for sidebar rows and page header stamps (uses Roly for Overview,
/// or the module's spot object on its torn scrap for the 9 module pages).
public struct PixelBadgeView: View {
    enum Kind {
        case roly(RolyPose)
        case spot(ArtObject)
        case icon(ArtObject)
    }

    let kind: Kind
    var showsScrapShadow: Bool = false
    @Environment(\.colorScheme) private var scheme

    public init(_ object: ArtObject, showsScrapShadow: Bool = false) {
        self.kind = .spot(object)
        self.showsScrapShadow = showsScrapShadow
    }

    public init(icon object: ArtObject) {
        self.kind = .icon(object)
    }

    public init(roly pose: RolyPose = .idle) {
        self.kind = .roly(pose)
    }

    public var body: some View {
        let dark = scheme == .dark
        let img: CGImage? = switch kind {
        case .roly(let pose): PixelArt.roly(pose, dark: dark)
        case .spot(let obj): PixelArt.spot(obj)
        case .icon(let obj): PixelArt.icon(obj)
        }
        let shadow: CGImage? = switch kind {
        case .roly, .icon: nil
        case .spot(let obj): showsScrapShadow && !dark ? PixelArt.spotShadow(obj) : nil
        }
        if let img {
            PixelSprite(image: img, shadow: shadow)
                .accessibilityHidden(true)
        } else {
            EmptyView()
        }
    }
}

/// Crisp 16-bit pixel exhaust fan icon matching the Overview workshop wall fan.
/// Rotates in stepped increments proportional to `rpm`; still under Reduce Motion.
public struct PixelFanView: View {
    let rpm: Double
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(rpm: Double) {
        self.rpm = rpm
    }

    public var body: some View {
        let spinning = rpm > 50 && !reduceMotion
        let interval = spinning ? max(0.08, min(0.45, 500.0 / max(rpm, 100))) : 1.0
        Group {
            if spinning {
                TimelineView(.periodic(from: .now, by: interval)) { ctx in
                    let step = Int(ctx.date.timeIntervalSinceReferenceDate / interval) % 2
                    fanCanvas(step: step)
                }
            } else {
                fanCanvas(step: 0)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func fanCanvas(step: Int) -> some View {
        Canvas { context, size in
            let s = min(size.width, size.height)
            let px = s / 16.0
            let dark = scheme == .dark
            let frame = dark ? Color(hex: 0x59627E) : Color(hex: 0x2A1E1A)
            let body = dark ? Color(hex: 0x32394D) : Color(hex: 0x8F94A0)
            let recess = dark ? Color(hex: 0x161A26) : Color(hex: 0x2B3040)
            let blade = dark ? Color(hex: 0x8FA0C4) : Color(hex: 0xB8BECC)
            let hub = dark ? Color(hex: 0xD8A43E) : Color(hex: 0xC9A24A)

            func fillPx(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1, _ color: Color) {
                context.fill(Path(CGRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: CGFloat(w) * px, height: CGFloat(h) * px)), with: .color(color))
            }

            fillPx(1, 0, 14, 16, frame)
            fillPx(0, 1, 16, 14, frame)
            fillPx(1, 1, 14, 14, body)
            fillPx(2, 2, 1, 1, frame); fillPx(13, 2, 1, 1, frame)
            fillPx(2, 13, 1, 1, frame); fillPx(13, 13, 1, 1, frame)
            fillPx(4, 2, 8, 12, recess)
            fillPx(2, 4, 12, 8, recess)
            fillPx(3, 3, 10, 10, recess)

            if step == 0 {
                fillPx(6, 3, 4, 3, blade)
                fillPx(6, 10, 4, 3, blade)
                fillPx(3, 6, 3, 4, blade)
                fillPx(10, 6, 3, 4, blade)
            } else {
                fillPx(4, 4, 3, 3, blade)
                fillPx(9, 4, 3, 3, blade)
                fillPx(4, 9, 3, 3, blade)
                fillPx(9, 9, 3, 3, blade)
            }
            fillPx(6, 6, 4, 4, frame)
            fillPx(7, 7, 2, 2, hub)
        }
    }
}
