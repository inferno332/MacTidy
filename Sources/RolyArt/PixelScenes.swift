// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

// MARK: - Shared Direction 2.6 Pixel Stage Helpers

@MainActor
private enum PixelStage {
    static func ink(_ dark: Bool) -> Color { dark ? Color(hex: 0x161924) : Color(hex: 0x2A1E1A) }
    static func rim(_ dark: Bool) -> Color { dark ? Color(hex: 0x59627E) : Color(hex: 0x2A1E1A) }
    static func paper(_ dark: Bool) -> Color { dark ? Color(hex: 0x1C242C) : Color(hex: 0xF0E8D8) }
    static func dot(_ dark: Bool) -> Color { dark ? Color(hex: 0xD2DCF0).opacity(0.085) : Color(hex: 0x4B3A2A).opacity(0.11) }

    /// Draws a Direction 2.6 brick workshop wall, wood plank floor, hanging enamel lamp with
    /// Bayer-dithered golden cone, and optional shelf with red oil can.
    static func drawWorkshopBackdrop(
        in context: inout GraphicsContext,
        size: CGSize,
        wall: Color,
        wallShade: Color,
        dark: Bool,
        leftPaperWidth: CGFloat = 0,
        lampXFraction: CGFloat = 0.56,
        floorY: CGFloat
    ) {
        let W = size.width, H = size.height
        let sceneStart = leftPaperWidth
        let px: CGFloat = 2

        // 1. Wall base + brick mortar seams
        context.fill(Path(CGRect(x: sceneStart, y: 0, width: W - sceneStart, height: floorY)), with: .color(wall))
        let brickH: CGFloat = 18
        let brickW: CGFloat = 38
        let mortar = wallShade.opacity(dark ? 0.55 : 0.42)
        var by: CGFloat = 14
        var rowIdx = 0
        while by < floorY {
            context.fill(Path(CGRect(x: sceneStart, y: by, width: W - sceneStart, height: px)), with: .color(mortar))
            var bx = sceneStart + (rowIdx.isMultiple(of: 2) ? 0 : brickW * 0.5)
            while bx < W {
                context.fill(Path(CGRect(x: bx, y: by - brickH, width: px, height: brickH)), with: .color(mortar))
                bx += brickW
            }
            by += brickH
            rowIdx += 1
        }

        // 2. Subtle wood wainscot ceiling beam strip
        context.fill(Path(CGRect(x: sceneStart, y: 0, width: W - sceneStart, height: 14)), with: .color(dark ? Color(hex: 0x3A251B) : Color(hex: 0x6E452B)))
        context.fill(Path(CGRect(x: sceneStart, y: 12, width: W - sceneStart, height: px)), with: .color(ink(dark)))
        var beamX = sceneStart + 44
        while beamX < W {
            context.fill(Path(CGRect(x: beamX, y: 0, width: 10, height: 12)), with: .color(dark ? Color(hex: 0x4E3323) : Color(hex: 0x8A5936)))
            beamX += 86
        }

        // 3. Lower wall panel rail
        let railY = floorY - 34
        context.fill(Path(CGRect(x: sceneStart, y: railY, width: W - sceneStart, height: floorY - railY)), with: .color(wallShade.opacity(0.32)))
        context.fill(Path(CGRect(x: sceneStart, y: railY, width: W - sceneStart, height: px)), with: .color(wallShade.opacity(0.75)))

        // 4. Warm wooden plank floor
        let floorBase = dark ? Color(hex: 0x4A2E1E) : Color(hex: 0xA86E42)
        let floorDark = dark ? Color(hex: 0x331F14) : Color(hex: 0x7C4A2A)
        let floorLight = dark ? Color(hex: 0x5C3A26) : Color(hex: 0xBE8454)
        context.fill(Path(CGRect(x: sceneStart, y: floorY, width: W - sceneStart, height: H - floorY)), with: .color(floorBase))
        context.fill(Path(CGRect(x: sceneStart, y: floorY, width: W - sceneStart, height: px)), with: .color(ink(dark)))
        var py = floorY + 10
        while py < H {
            context.fill(Path(CGRect(x: sceneStart, y: py, width: W - sceneStart, height: px)), with: .color(floorDark.opacity(0.65)))
            py += 11
        }
        var plankX = sceneStart + 48
        var pIdx = 0
        while plankX < W {
            context.fill(Path(CGRect(x: plankX, y: floorY + 2 + CGFloat(pIdx % 2) * 11, width: px, height: 10)), with: .color(floorDark.opacity(0.55)))
            context.fill(Path(CGRect(x: plankX - 30, y: floorY + 4, width: 14, height: px)), with: .color(floorLight.opacity(0.45)))
            plankX += 76
            pIdx += 1
        }

        // 5. Hanging enamel lamp + Bayer-dithered golden light cone (stronger in Dark Mode)
        let lampX = sceneStart + (W - sceneStart) * lampXFraction
        if W - sceneStart > 220 {
            var cone = Path()
            cone.move(to: CGPoint(x: lampX - 10, y: 36))
            cone.addLine(to: CGPoint(x: lampX + 10, y: 36))
            cone.addLine(to: CGPoint(x: lampX + 120, y: floorY + 10))
            cone.addLine(to: CGPoint(x: lampX - 120, y: floorY + 10))
            cone.closeSubpath()

            context.drawLayer { layer in
                layer.clip(to: cone)
                let dotColor = (dark ? Color(hex: 0xF5CB6E) : Color(hex: 0xFFF4CE)).opacity(dark ? 0.22 : 0.16)
                let dStep: CGFloat = 4
                var dy: CGFloat = 36
                var r = 0
                while dy < floorY + 10 {
                    var dx = lampX - 124
                    var c = 0
                    while dx < lampX + 124 {
                        if (r + c).isMultiple(of: 2) {
                            let falloff = 1.0 - max(0, (dy - 36) / max(floorY, 1)) * 0.65
                            if falloff > 0.25 {
                                layer.fill(Path(CGRect(x: dx, y: dy, width: 2, height: 2)), with: .color(dotColor.opacity(falloff)))
                            }
                        }
                        dx += dStep
                        c += 1
                    }
                    dy += dStep
                    r += 1
                }
            }

            // Cord + shade + warm bulb
            context.fill(Path(CGRect(x: lampX - 1, y: 12, width: 2, height: 18)), with: .color(ink(dark)))
            context.fill(Path(CGRect(x: lampX - 14, y: 30, width: 28, height: 6)), with: .color(dark ? Color(hex: 0x3D465C) : Color(hex: 0x4A5264)))
            context.fill(Path(CGRect(x: lampX - 8, y: 26, width: 16, height: 4)), with: .color(dark ? Color(hex: 0x525D78) : Color(hex: 0x677188)))
            context.stroke(Path(CGRect(x: lampX - 14, y: 30, width: 28, height: 6)), with: .color(ink(dark)), lineWidth: 1.5)
            context.fill(Path(CGRect(x: lampX - 4, y: 36, width: 8, height: 4)), with: .color(Color(hex: 0xFFE28A)))
        }

        // 6. Optional hand-torn archival paper strip on the left (for legends / margin)
        if leftPaperWidth > 0 {
            drawTornLeftPaper(in: &context, size: size, width: leftPaperWidth, dark: dark)
        }
    }

    static func drawTornLeftPaper(in context: inout GraphicsContext, size: CGSize, width: CGFloat, dark: Bool) {
        let H = size.height
        let stepY: CGFloat = 6
        var ripPoints: [CGPoint] = []
        var y: CGFloat = 0
        var i = 0
        while y <= H + stepY {
            // Deterministic jagged pixel tear profile
            let wave = sin(Double(i) * 1.17) * 5 + cos(Double(i) * 2.41) * 3
            let rx = width + CGFloat(wave).rounded()
            ripPoints.append(CGPoint(x: rx, y: y))
            y += stepY
            i += 1
        }

        // Cast coarse Bayer dither drop shadow onto wall behind rip
        for p in ripPoints {
            let sx = p.x + 4
            let sh = stepY
            let shadowColor = dark ? Color.black.opacity(0.45) : Color(hex: 0x2A1E1A).opacity(0.24)
            context.fill(Path(CGRect(x: sx, y: p.y, width: 4, height: sh)), with: .color(shadowColor))
            if Int(p.y / stepY).isMultiple(of: 2) {
                context.fill(Path(CGRect(x: sx + 4, y: p.y, width: 2, height: sh)), with: .color(shadowColor.opacity(0.7)))
            }
        }

        // Fibrous pale torn rim
        var rimPath = Path()
        rimPath.move(to: CGPoint(x: 0, y: 0))
        for p in ripPoints { rimPath.addLine(to: CGPoint(x: p.x + 3, y: p.y)) }
        rimPath.addLine(to: CGPoint(x: 0, y: H))
        rimPath.closeSubpath()
        context.fill(rimPath, with: .color(dark ? Color(hex: 0x7A859F) : Color(hex: 0xFAF5EA)))

        // Main archival paper fill
        var paperPath = Path()
        paperPath.move(to: CGPoint(x: 0, y: 0))
        for p in ripPoints { paperPath.addLine(to: p) }
        paperPath.addLine(to: CGPoint(x: 0, y: H))
        paperPath.closeSubpath()
        context.fill(paperPath, with: .color(paper(dark)))

        // Dot grid inside left paper strip
        let dotC = dot(dark)
        var gx: CGFloat = 10
        while gx < width - 8 {
            var gy: CGFloat = 12
            while gy < H - 8 {
                context.fill(Path(CGRect(x: gx, y: gy, width: 1.5, height: 1.5)), with: .color(dotC))
                gy += 14
            }
            gx += 14
        }
    }

    static func shortLabel(_ text: String, max limit: Int = 14) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        return String(trimmed.prefix(limit - 1)) + "…"
    }

    static func drawPixelLabel(in context: inout GraphicsContext, title: String, detail: String, x: CGFloat, y: CGFloat, selected: Bool, dark: Bool) {
        let bg = selected
            ? (dark ? Color(hex: 0xD0654E) : Color(hex: 0x1B1815))
            : (dark ? Color(hex: 0x1E1C19) : Color(hex: 0xF7F1E4))
        let fg = selected
            ? (dark ? Color(hex: 0x141210) : Color(hex: 0xF7F1E4))
            : (dark ? Color(hex: 0xEDE7DA) : Color(hex: 0x1B1815))
        let sub = selected
            ? fg.opacity(0.86)
            : (dark ? Color(hex: 0x9E9689) : Color(hex: 0x5C554B))

        let tText = Text(title).font(.system(size: 10.5, weight: .bold)).foregroundColor(fg)
        let dText = Text(detail).font(.system(size: 9.5, weight: .medium)).monospacedDigit().foregroundColor(sub)
        let resolvedT = context.resolve(tText)
        let resolvedD = context.resolve(dText)
        let tw = max(resolvedT.measure(in: CGSize(width: 136, height: 20)).width,
                     resolvedD.measure(in: CGSize(width: 136, height: 20)).width)
        let box = CGRect(x: x - tw / 2 - 7, y: y, width: tw + 14, height: 28)
        context.fill(Path(box), with: .color(bg))
        context.stroke(Path(box), with: .color(selected ? ink(dark) : (dark ? Color(hex: 0x615B52) : Color(hex: 0x2A1E1A))), lineWidth: 1.2)
        context.draw(resolvedT, at: CGPoint(x: x, y: y + 8), anchor: .center)
        context.draw(resolvedD, at: CGPoint(x: x, y: y + 20), anchor: .center)
    }

    static func drawPixelFlag(in context: inout GraphicsContext, x: CGFloat, topY: CGFloat, height: CGFloat, color: Color, dark: Bool) {
        context.fill(Path(CGRect(x: x - 1, y: topY, width: 2, height: height)), with: .color(ink(dark)))
        var flag = Path()
        flag.move(to: CGPoint(x: x + 1, y: topY))
        flag.addLine(to: CGPoint(x: x + 18, y: topY + 2))
        flag.addLine(to: CGPoint(x: x + 14, y: topY + 7))
        flag.addLine(to: CGPoint(x: x + 18, y: topY + 12))
        flag.addLine(to: CGPoint(x: x + 1, y: topY + 12))
        flag.closeSubpath()
        context.fill(flag, with: .color(color))
        context.stroke(flag, with: .color(ink(dark)), lineWidth: 1.2)
    }

    static func drawTrashBin(in context: inout GraphicsContext, x: CGFloat, floorY: CGFloat, open: Bool, dark: Bool) {
        let bw: CGFloat = 34, bh: CGFloat = 38
        let rect = CGRect(x: x - bw / 2, y: floorY - bh + 2, width: bw, height: bh)
        let body = Color(hex: 0xD0654E)
        let shade = Color(hex: 0xA9503A)
        context.fill(Path(CGRect(x: rect.minX + 3, y: floorY + 2, width: bw, height: 4)), with: .color(Color.black.opacity(0.28)))
        context.fill(Path(rect), with: .color(body))
        context.fill(Path(CGRect(x: rect.midX + 4, y: rect.minY, width: rect.maxX - rect.midX - 4, height: bh)), with: .color(shade))
        // Vertical ribs
        for ox in [7, 16, 25] {
            context.fill(Path(CGRect(x: rect.minX + CGFloat(ox), y: rect.minY + 6, width: 2, height: bh - 10)), with: .color(shade.opacity(0.85)))
        }
        context.stroke(Path(rect), with: .color(ink(dark)), lineWidth: 1.5)
        // Lid
        context.drawLayer { layer in
            if open {
                layer.translateBy(x: rect.minX, y: rect.minY)
                layer.rotate(by: .degrees(-26))
                let lid = CGRect(x: -3, y: -6, width: bw + 6, height: 6)
                layer.fill(Path(lid), with: .color(body))
                layer.stroke(Path(lid), with: .color(ink(dark)), lineWidth: 1.5)
            } else {
                let lid = CGRect(x: rect.minX - 3, y: rect.minY - 6, width: bw + 6, height: 6)
                layer.fill(Path(lid), with: .color(body))
                layer.stroke(Path(lid), with: .color(ink(dark)), lineWidth: 1.5)
            }
        }
    }

    static func drawCrate(in context: inout GraphicsContext, rect: CGRect, highlight: Bool, dark: Bool) {
        let base = highlight ? Color(hex: 0xD8A43E) : Color(hex: 0xB8824D)
        let shade = highlight ? Color(hex: 0xB88224) : Color(hex: 0x8F5E34)
        context.fill(Path(rect), with: .color(base))
        context.fill(Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 5)), with: .color(highlight ? Color(hex: 0xECC468) : Color(hex: 0xCFA070)))
        context.fill(Path(CGRect(x: rect.maxX - min(10, rect.width * 0.25), y: rect.minY, width: min(10, rect.width * 0.25), height: rect.height)), with: .color(shade))
        // Diagonal brace
        var diag = Path()
        diag.move(to: CGPoint(x: rect.minX + 5, y: rect.maxY - 5))
        diag.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.minY + 5))
        context.stroke(diag, with: .color(shade), lineWidth: 2.5)
        context.stroke(Path(rect.insetBy(dx: 4, dy: 4)), with: .color(shade.opacity(0.75)), lineWidth: 1.5)
        context.stroke(Path(rect), with: .color(ink(dark)), lineWidth: 1.6)
    }

    static func drawDrum(in context: inout GraphicsContext, rect: CGRect, highlight: Bool, dark: Bool) {
        let base = highlight ? Color(hex: 0xD0654E) : Color(hex: 0x5E6670)
        let shade = highlight ? Color(hex: 0xA9503A) : Color(hex: 0x434952)
        context.fill(Path(rect), with: .color(base))
        context.fill(Path(CGRect(x: rect.maxX - rect.width * 0.3, y: rect.minY, width: rect.width * 0.3, height: rect.height)), with: .color(shade))
        context.fill(Path(CGRect(x: rect.minX + 4, y: rect.minY + 4, width: 3, height: rect.height - 8)), with: .color(Color.white.opacity(0.18)))
        for fy in [0.33, 0.66] {
            context.fill(Path(CGRect(x: rect.minX - 1, y: rect.minY + rect.height * fy, width: rect.width + 2, height: 2.5)), with: .color(ink(dark).opacity(0.75)))
        }
        context.stroke(Path(rect), with: .color(ink(dark)), lineWidth: 1.6)
    }
}

// MARK: - 1. Clean Up: Pixel Workshop

struct PixelWorkshopView: View {
    let piles: [SceneItem]
    let phase: WorkshopScene.Phase
    let reserve: CGFloat
    let tap: ((String) -> Void)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let wall = dark ? Color(hex: 0x6E5A2A) : Color(hex: 0xD8B059)
        let wallShade = dark ? Color(hex: 0x473919) : Color(hex: 0xAE883B)
        let leftStrip: CGFloat = (phase == .found && reserve == 0) ? 116 : 0
        let pose: RolyPose = switch phase {
        case .idle: .idle
        case .scanning: .working
        case .found: .discovering
        case .moving: .cleaning
        case .done: .celebrating
        case .empty: .resting
        }

        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let floorY = H - 36
            let stageX = leftStrip + 16
            let binX = W - 46
            let rolyX = binX - 96
            let usableW = max(120, rolyX - 50 - stageX)
            let shown = piles.fitting(usableW, slot: 86)
            let selectedSize = piles.filter { $0.selected > 0.5 }.count
            let skippedSize = max(0, piles.count - selectedSize)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    PixelStage.drawWorkshopBackdrop(in: &context, size: size, wall: wall, wallShade: wallShade, dark: dark, leftPaperWidth: leftStrip, lampXFraction: 0.52, floorY: floorY)

                    // Left paper legend (Selected / Skipped)
                    if leftStrip > 0 {
                        PixelStage.drawPixelFlag(in: &context, x: 18, topY: 38, height: 22, color: Color(hex: 0xD0654E), dark: dark)
                        let selText = context.resolve(Text("Selected (\(selectedSize))").font(.system(size: 11, weight: .semibold)).foregroundColor(dark ? Color(hex: 0xECEEF4) : Color(hex: 0x2A1E1A)))
                        context.draw(selText, at: CGPoint(x: 42, y: 48), anchor: .leading)

                        context.fill(Path(ellipseIn: CGRect(x: 15, y: 78, width: 7, height: 7)), with: .color(dark ? Color(hex: 0x6F7A94) : Color(hex: 0x8C857B)))
                        let skText = context.resolve(Text("Skipped (\(skippedSize))").font(.system(size: 11)).foregroundColor(dark ? Color(hex: 0x9AA5BA) : Color(hex: 0x5C5349)))
                        context.draw(skText, at: CGPoint(x: 42, y: 82), anchor: .leading)
                    }

                    // Clutter heaps sized by real bytes
                    let spacing = usableW / CGFloat(max(shown.count, 1))
                    for (idx, item) in shown.enumerated() {
                        let cx = stageX + spacing * (CGFloat(idx) + 0.5)
                        let scale = 0.58 + CGFloat(item.weight) * 0.48
                        let hw = 54 * scale
                        let hh = 46 * scale
                        let isSel = item.selected > 0
                        let rect = CGRect(x: cx - hw / 2, y: floorY - hh + 4, width: hw, height: hh)

                        // Ground shadow
                        context.fill(Path(ellipseIn: CGRect(x: cx - hw * 0.55, y: floorY, width: hw * 1.1, height: 8)), with: .color(Color.black.opacity(dark ? 0.35 : 0.2)))

                        // Distinct pixel heap look per group index
                        if idx % 3 == 0 {
                            // Grey fuzzy dust ball
                            context.fill(Path(roundedRect: rect, cornerRadius: hw * 0.42), with: .color(Color(hex: 0x9A9EA6)))
                            context.fill(Path(roundedRect: rect.insetBy(dx: 5, dy: 6).offsetBy(dx: -3, dy: -3), cornerRadius: hw * 0.36), with: .color(Color(hex: 0xB8BCC4)))
                            context.stroke(Path(roundedRect: rect, cornerRadius: hw * 0.42), with: .color(PixelStage.ink(dark)), lineWidth: 1.6)
                        } else if idx % 3 == 1 {
                            // Stacked paper scraps
                            PixelStage.drawCrate(in: &context, rect: rect, highlight: isSel, dark: dark)
                        } else {
                            // Crumpled cache crumbs
                            let lower = CGRect(x: rect.minX, y: rect.midY - 2, width: rect.width, height: rect.height * 0.55)
                            let upper = CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY, width: rect.width * 0.72, height: rect.height * 0.55)
                            PixelStage.drawCrate(in: &context, rect: lower, highlight: isSel, dark: dark)
                            PixelStage.drawDrum(in: &context, rect: upper, highlight: isSel, dark: dark)
                        }

                        if isSel {
                            PixelStage.drawPixelFlag(in: &context, x: cx, topY: rect.minY - 28, height: 28, color: item.selected >= 0.99 ? Color(hex: 0xD0654E) : Color(hex: 0xD8A43E), dark: dark)
                        }
                        PixelStage.drawPixelLabel(in: &context, title: PixelStage.shortLabel(item.title), detail: item.detail, x: cx, y: min(H - 30, floorY + 6), selected: isSel, dark: dark)
                    }

                    // Pixel trash bin
                    PixelStage.drawTrashBin(in: &context, x: binX, floorY: floorY, open: phase == .moving || phase == .done, dark: dark)
                }

                // Real pixel Roly sprite positioned cleanly beside the bin
                if let roly = PixelArt.roly(pose, dark: dark) {
                    PixelSprite(image: roly)
                        .frame(width: 96, height: 84)
                        .position(x: rolyX, y: floorY - 38)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { pt in
                guard let tap, !shown.isEmpty else { return }
                let spacing = usableW / CGFloat(shown.count)
                let idx = Int((pt.x - stageX) / spacing)
                if idx >= 0 && idx < shown.count { tap(shown[idx].id) }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 2. Uninstall Apps: Pixel Departure Station

struct PixelStationView: View {
    let packages: [SceneItem]
    let isMoving: Bool
    let reserve: CGFloat
    let tap: ((String) -> Void)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let wall = dark ? Color(hex: 0x2E4168) : Color(hex: 0x8BA5CE)
        let wallShade = dark ? Color(hex: 0x1E2C47) : Color(hex: 0x627EA8)
        let pose: RolyPose = isMoving ? .cleaning : .idle

        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let floorY = H - 38
            let stageX: CGFloat = 20
            let rolyX = W - 70
            let usableW = max(120, rolyX - 60 - stageX)
            let shown = packages.fitting(usableW, slot: 92)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    PixelStage.drawWorkshopBackdrop(in: &context, size: size, wall: wall, wallShade: wallShade, dark: dark, lampXFraction: 0.48, floorY: floorY)

                    let spacing = usableW / CGFloat(max(shown.count, 1))
                    for (idx, item) in shown.enumerated() {
                        let cx = stageX + spacing * (CGFloat(idx) + 0.5)
                        let s = 0.58 + CGFloat(item.weight) * 0.45
                        let bw = 62 * s, bh = 54 * s
                        let isSel = item.selected > 0
                        let rect = CGRect(x: cx - bw / 2, y: floorY - bh + 2, width: bw, height: bh)
                        context.fill(Path(ellipseIn: CGRect(x: cx - bw * 0.55, y: floorY, width: bw * 1.1, height: 8)), with: .color(Color.black.opacity(dark ? 0.35 : 0.2)))
                        PixelStage.drawCrate(in: &context, rect: rect, highlight: isSel, dark: dark)
                        // Tape strip across parcel top
                        context.fill(Path(CGRect(x: rect.midX - 5, y: rect.minY, width: 10, height: min(16, bh * 0.35))), with: .color(Color(hex: 0xEDE6D8).opacity(0.85)))
                        if isSel {
                            PixelStage.drawPixelFlag(in: &context, x: cx, topY: rect.minY - 26, height: 26, color: Color(hex: 0xD0654E), dark: dark)
                        }
                        PixelStage.drawPixelLabel(in: &context, title: PixelStage.shortLabel(item.title), detail: item.detail, x: cx, y: min(H - 30, floorY + 6), selected: isSel, dark: dark)
                    }
                }

                if let roly = PixelArt.roly(pose, dark: dark) {
                    PixelSprite(image: roly)
                        .frame(width: 92, height: 80)
                        .position(x: rolyX, y: floorY - 36)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { pt in
                guard let tap, !shown.isEmpty else { return }
                let spacing = usableW / CGFloat(shown.count)
                let idx = Int((pt.x - stageX) / spacing)
                if idx >= 0 && idx < shown.count { tap(shown[idx].id) }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 3. Disk Usage: Pixel Warehouse

struct PixelWarehouseView: View {
    let containers: [SceneItem]
    let isScanning: Bool
    let reserve: CGFloat
    let tap: ((String) -> Void)?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let wall = dark ? Color(hex: 0x3E6B5C) : Color(hex: 0x94C4AE)
        let wallShade = dark ? Color(hex: 0x26443A) : Color(hex: 0x6A9A84)
        let pose: RolyPose = isScanning ? .working : .idle

        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let floorY = H - 38
            let stageX: CGFloat = 20
            let rolyX = W - 66
            let usableW = max(120, rolyX - 60 - stageX)
            let shown = containers.fitting(usableW, slot: 86)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    PixelStage.drawWorkshopBackdrop(in: &context, size: size, wall: wall, wallShade: wallShade, dark: dark, lampXFraction: 0.46, floorY: floorY)

                    let spacing = usableW / CGFloat(max(shown.count, 1))
                    for (idx, item) in shown.enumerated() {
                        let cx = stageX + spacing * (CGFloat(idx) + 0.5)
                        let s = 0.5 + CGFloat(item.weight) * 0.58
                        let bw = 56 * min(s, 1.0), bh = 68 * s
                        let isSel = item.selected > 0
                        let isDir = item.extra > 0.5
                        let rect = CGRect(x: cx - bw / 2, y: floorY - bh + 2, width: bw, height: bh)
                        context.fill(Path(ellipseIn: CGRect(x: cx - bw * 0.55, y: floorY, width: bw * 1.1, height: 8)), with: .color(Color.black.opacity(dark ? 0.35 : 0.2)))
                        if isDir {
                            PixelStage.drawCrate(in: &context, rect: rect, highlight: isSel, dark: dark)
                        } else {
                            PixelStage.drawDrum(in: &context, rect: rect, highlight: isSel, dark: dark)
                        }
                        PixelStage.drawPixelLabel(in: &context, title: PixelStage.shortLabel(item.title), detail: item.detail, x: cx, y: min(H - 30, floorY + 6), selected: isSel, dark: dark)
                    }
                }

                if let roly = PixelArt.roly(pose, dark: dark) {
                    PixelSprite(image: roly)
                        .frame(width: 90, height: 78)
                        .position(x: rolyX, y: floorY - 35)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { pt in
                guard let tap, !shown.isEmpty else { return }
                let spacing = usableW / CGFloat(shown.count)
                let idx = Int((pt.x - stageX) / spacing)
                if idx >= 0 && idx < shown.count { tap(shown[idx].id) }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 4. Processes: Pixel Control Room Boilers

struct PixelControlRoomView: View {
    let machines: [SceneItem]
    let reserve: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let wall = dark ? Color(hex: 0x7A3B32) : Color(hex: 0xD6735F)
        let wallShade = dark ? Color(hex: 0x4F2520) : Color(hex: 0xA85240)

        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height
            let floorY = H - 38
            let stageX: CGFloat = 24
            let rolyX = W - 66
            let usableW = max(140, rolyX - 64 - stageX)
            let shown = Array(machines.prefix(4))
            let busiest = shown.first?.weight ?? 0
            let pose: RolyPose = busiest > 0.7 ? .worried : .idle

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    PixelStage.drawWorkshopBackdrop(in: &context, size: size, wall: wall, wallShade: wallShade, dark: dark, lampXFraction: 0.44, floorY: floorY)

                    let spacing = usableW / CGFloat(max(shown.count, 1))
                    for (idx, item) in shown.enumerated() {
                        let cx = stageX + spacing * (CGFloat(idx) + 0.5)
                        let bw: CGFloat = min(84, spacing - 22)
                        let bh: CGFloat = 58 + CGFloat(item.extra) * 34
                        let rect = CGRect(x: cx - bw / 2, y: floorY - bh + 2, width: bw, height: bh)
                        let isHot = idx == 0 && item.weight > 0.4

                        // Chimney + pixel steam puffs
                        let chim = CGRect(x: cx - 7, y: rect.minY - 14, width: 14, height: 14)
                        context.fill(Path(chim), with: .color(dark ? Color(hex: 0x3D434E) : Color(hex: 0x5E6670)))
                        context.stroke(Path(chim), with: .color(PixelStage.ink(dark)), lineWidth: 1.4)
                        if item.weight > 0.15 {
                            let puffColor = (dark ? Color(hex: 0xEAE6DA) : Color.white).opacity(0.75)
                            context.fill(Path(CGRect(x: cx - 4, y: chim.minY - 10, width: 10, height: 8)), with: .color(puffColor))
                            if item.weight > 0.45 {
                                context.fill(Path(CGRect(x: cx + 2, y: chim.minY - 19, width: 12, height: 8)), with: .color(puffColor.opacity(0.65)))
                            }
                        }

                        // Boiler body (copper/slate)
                        let body = isHot ? Color(hex: 0xC86B42) : Color(hex: 0x5E6670)
                        let shade = isHot ? Color(hex: 0x8F4428) : Color(hex: 0x3E454E)
                        context.fill(Path(rect), with: .color(body))
                        context.fill(Path(CGRect(x: rect.maxX - bw * 0.28, y: rect.minY, width: bw * 0.28, height: rect.height)), with: .color(shade))
                        // Top brass band
                        context.fill(Path(CGRect(x: rect.minX - 2, y: rect.minY + 4, width: rect.width + 4, height: 5)), with: .color(Color(hex: 0xC9A24A)))
                        context.stroke(Path(rect), with: .color(PixelStage.ink(dark)), lineWidth: 1.6)

                        // Round pressure gauge (CPU needle)
                        let gr: CGFloat = 11
                        let gCenter = CGPoint(x: cx, y: rect.minY + 26)
                        let gRect = CGRect(x: gCenter.x - gr, y: gCenter.y - gr, width: gr * 2, height: gr * 2)
                        context.fill(Path(ellipseIn: gRect), with: .color(Color(hex: 0xF7F1E4)))
                        context.stroke(Path(ellipseIn: gRect), with: .color(PixelStage.ink(dark)), lineWidth: 1.5)
                        let angle = (-135.0 + item.weight * 270.0) * .pi / 180.0
                        var needle = Path()
                        needle.move(to: gCenter)
                        needle.addLine(to: CGPoint(x: gCenter.x + cos(angle - .pi / 2) * (gr - 3), y: gCenter.y + sin(angle - .pi / 2) * (gr - 3)))
                        context.stroke(needle, with: .color(item.weight > 0.7 ? Color(hex: 0xD04536) : Color(hex: 0x2A1E1A)), lineWidth: 1.6)

                        // Glowing grate / memory bar window
                        let winW = bw - 20
                        let winRect = CGRect(x: cx - winW / 2, y: rect.maxY - 18, width: winW, height: 10)
                        context.fill(Path(winRect), with: .color(Color(hex: 0x1A1E28)))
                        let fillW = max(3, winW * CGFloat(item.extra))
                        context.fill(Path(CGRect(x: winRect.minX + 1, y: winRect.minY + 1, width: max(0, fillW - 2), height: winRect.height - 2)), with: .color(isHot ? Color(hex: 0xF59F42) : Color(hex: 0x6F8DCC)))
                        context.stroke(Path(winRect), with: .color(PixelStage.ink(dark)), lineWidth: 1.2)

                        PixelStage.drawPixelLabel(in: &context, title: PixelStage.shortLabel(item.title), detail: item.detail, x: cx, y: min(H - 30, floorY + 6), selected: isHot, dark: dark)
                    }
                }

                if let roly = PixelArt.roly(pose, dark: dark) {
                    PixelSprite(image: roly)
                        .frame(width: 88, height: 76)
                        .position(x: rolyX, y: floorY - 34)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
