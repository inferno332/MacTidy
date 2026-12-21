// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

// MARK: - 1. Overview: Interactive 16-bit Office Diorama

/// Interactive areas inside Roly's Overview Office so clicking a real prop jumps straight to the
/// relevant page or plays Roly's pill-bug roll Easter egg.
public enum OfficePart: String, Sendable {
    case cpu
    case memory
    case disk
    case roly
}

/// Full-bleed layered 16-bit Office diorama: empty torn-paper workshop backdrop on the right,
/// hosted live in GPU SpriteKit (`OfficeSKScene`) with spinning wall exhaust fan (`fanRpm`),
/// scrolling Mac CRT oscilloscope + analog dial + steam, 1...5 RAM crates, Disk filing cabinet,
/// and cursor-following 4-frame walking / click-to-roll Roly.
public struct InteractiveOfficeScene: View {
    let cpu: Double
    let memory: Double
    let disk: Double
    let fanRpm: Double
    let labels: [(String, String)]
    let mood: OfficeMood
    let reserve: CGFloat
    let paperOverride: Color?
    let onSelectPart: ((OfficePart) -> Void)?

    @State private var hovered: OfficePart?
    @State private var rolyRolled: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage

    public init(
        cpu: Double,
        memory: Double,
        disk: Double,
        fanRpm: Double = 0,
        labels: [(String, String)],
        mood: OfficeMood,
        reserve: CGFloat,
        paperOverride: Color? = nil,
        onSelectPart: ((OfficePart) -> Void)? = nil
    ) {
        self.cpu = cpu
        self.memory = memory
        self.disk = disk
        self.fanRpm = fanRpm
        self.labels = labels
        self.mood = mood
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.onSelectPart = onSelectPart
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let spec = PixelArt.officeRoomSpec(dark: dark)
            let tearX = spec?.tearX ?? 0.3311
            let aspect = spec.map { CGFloat($0.image.width) / max(CGFloat($0.image.height), 1) } ?? (447.0 / 251.0)
            let g = DioramaLayout.officeGeometry(width: W, height: H, reserve: reserve, tearX: tearX, imageAspect: aspect)
            let s = g.propScale
            let floorY = g.floorY
            let stageLeft = g.floorLeftX + 26 * s
            let stageRight = max(stageLeft + 150 * s, W - 22 * s)
            let span = stageRight - stageLeft
            let ramX = stageLeft + span * 0.11
            let macX = stageLeft + span * 0.58
            let diskX = stageLeft + span * 0.88
            let rolyPos = rolySnapshotPosition(mood: mood, ramX: ramX, macX: macX, diskX: diskX, scale: s)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .office, reserve: reserve, paperOverride: paperOverride)

                if liveStage {
                    DioramaSKHost(
                        state: OfficeSKScene.State(
                            cpu: cpu,
                            memory: memory,
                            disk: disk,
                            fanRpm: fanRpm,
                            mood: mood,
                            reserve: reserve,
                            dark: dark
                        ),
                        makeScene: { OfficeSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverPart = { part, didRoll in
                                hovered = part
                                rolyRolled = didRoll
                            }
                            scene.onSelectPart = onSelectPart
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, s: s, floorY: floorY, ramX: ramX, macX: macX, diskX: diskX, rolyPos: rolyPos)
                }

                // Crisp Retina Editorial hover plaque (zero clutter at rest)
                if let hovered {
                    let (title, detail, tagX, tagY) = hoverTag(for: hovered, ramX: ramX, macX: macX, diskX: diskX, rolyX: rolyPos.x, floorY: floorY, scale: s)
                    let estWidth = max(128, CGFloat(max(title.count, detail.count)) * 6.6 + 22)
                    DioramaNameplate(title: title, detail: detail, highlighted: true)
                        .position(x: DioramaLayout.clampedTagX(tagX, tagWidth: estWidth, in: W, margin: 12), y: max(22, tagY))
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, s: CGFloat, floorY: CGFloat, ramX: CGFloat, macX: CGFloat, diskX: CGFloat, rolyPos: (x: CGFloat, pose: RolyPose, facingLeft: Bool)) -> some View {
        let crates = DioramaLayout.crateStackCount(memoryPercent: memory)
        let isTight = mood == .crowded || memory >= 80
        let leanDeg = DioramaLayout.crateLeanDegrees(memoryPercent: memory, isTight: isTight)
        let diskFull = mood == .stuffed || disk >= 82
        let cpuFrac = min(max(cpu / 100.0, 0), 1)
        let steamIntensity = mood == .hot ? max(cpuFrac, 0.85) : cpuFrac

        if let crateImg = PixelArt.prop(.crateRam, dark: dark) {
            let crateH: CGFloat = (28 * s).rounded()
            let stepH: CGFloat = (20 * s).rounded()
            let stackH = crateH + CGFloat(crates - 1) * stepH
            ZStack(alignment: .bottom) {
                Ellipse().fill(Color.black.opacity(dark ? 0.44 : 0.24)).frame(width: 44 * s, height: max(5, 8 * s)).offset(y: 3 * s)
                ForEach(0..<crates, id: \.self) { k in
                    let stepX = CGFloat(k * k) * CGFloat(leanDeg) * 0.15 * s + (k.isMultiple(of: 2) ? 0 : -1.5 * s)
                    let stepY = -CGFloat(k) * stepH
                    let rot = Double(k) * leanDeg * 0.35
                    Image(decorative: crateImg, scale: 1)
                        .resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                        .frame(height: crateH)
                        .rotationEffect(.degrees(rot), anchor: .bottom)
                        .offset(x: stepX, y: stepY)
                }
            }
            .frame(width: 60 * s, height: stackH + 14 * s, alignment: .bottom)
            .position(x: ramX, y: floorY - (stackH + 14 * s) / 2)
        }

        if let macImg = PixelArt.prop(.macMachine, dark: dark) {
            let macH: CGFloat = (90 * s).rounded()
            let macW: CGFloat = (macH * CGFloat(macImg.width) / max(CGFloat(macImg.height), 1)).rounded()
            let plumeH: CGFloat = 34 + CGFloat(min(max(steamIntensity, 0), 1)) * 14
            ZStack(alignment: .bottom) {
                GroundedPixelSprite(image: macImg, height: macH) { sz in
                    MacMachineOverlay(cpuFraction: cpuFrac, isHot: mood == .hot, size: sz)
                }
                PixelSteamPuffs(intensity: steamIntensity, dark: dark, seed: 1)
                    .offset(x: macW * 0.229 + 3.5, y: -(macH - 2))
            }
            .frame(width: max(macW, 44), height: macH + plumeH, alignment: .bottom)
            .position(x: macX, y: floorY - (macH + plumeH) / 2 + 2)
        }

        if let cabImg = PixelArt.prop(diskFull ? .cabinetOverflow : .cabinetClosed, dark: dark) {
            let cabH: CGFloat = (98 * s).rounded()
            GroundedPixelSprite(image: cabImg, height: cabH)
                .position(x: diskX, y: floorY - cabH / 2)
        }

        if let rolyImg = PixelArt.roly(rolyPos.pose, dark: dark) {
            let rolyH: CGFloat = (64 * s).rounded()
            // Native Roly PNG faces LEFT -> flip horizontally when facing RIGHT (`!facingLeft`)
            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: !rolyPos.facingLeft)
                .position(x: rolyPos.x, y: floorY + 10 * s - rolyH / 2)
        }
    }

    private func rolySnapshotPosition(mood: OfficeMood, ramX: CGFloat, macX: CGFloat, diskX: CGFloat, scale s: CGFloat) -> (x: CGFloat, pose: RolyPose, facingLeft: Bool) {
        switch mood {
        case .crowded: return (ramX + 46 * s, .worried, true)
        case .hot: return (macX - 56 * s, .worried, false)
        case .stuffed: return (diskX - 50 * s, .cleaning, false)
        case .checking: return (macX - 48 * s, .working, false)
        case .alarmed: return (macX - 50 * s, .worried, false)
        case .curious: return (macX - 48 * s, .discovering, false)
        case .calm: return ((ramX + macX) * 0.48, .idle, false)
        }
    }

    private func hoverTag(for part: OfficePart, ramX: CGFloat, macX: CGFloat, diskX: CGFloat, rolyX: CGFloat, floorY: CGFloat, scale s: CGFloat) -> (String, String, CGFloat, CGFloat) {
        switch part {
        case .cpu:
            let val = labels.indices.contains(0) ? labels[0].1 : "\(Int(cpu.rounded()))%"
            return (labels.indices.contains(0) ? labels[0].0 : "CPU", "\(val) · → Processes", macX, floorY - 122 * s)
        case .memory:
            let val = labels.indices.contains(1) ? labels[1].1 : "\(Int(memory.rounded()))%"
            return (labels.indices.contains(1) ? labels[1].0 : "Memory", "\(val) · → Processes", ramX, floorY - 124 * s)
        case .disk:
            let val = labels.indices.contains(2) ? labels[2].1 : "\(Int(disk.rounded()))%"
            return (labels.indices.contains(2) ? labels[2].0 : "Disk", "\(val) · → Disk Usage", diskX, floorY - 126 * s)
        case .roly:
            return ("Roly", rolyRolled ? "Click again → Inspect" : moodCaption, rolyX, floorY - 82 * s)
        }
    }

    private var moodCaption: String {
        switch mood {
        case .calm: "Click to roll!"
        case .checking: "Checking room…"
        case .curious: "Worth a look"
        case .alarmed: "Needs attention"
        case .hot: "Cooling down the Mac"
        case .crowded: "Holding up memory crates"
        case .stuffed: "Pushing disk drawer shut"
        }
    }
}

// MARK: - 2. Clean Up: Interactive 16-bit Workshop Diorama

public struct InteractiveWorkshopScene: View {
    let piles: [SceneItem]
    let phase: WorkshopScene.Phase
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        piles: [SceneItem],
        phase: WorkshopScene.Phase,
        reserve: CGFloat = 0,
        paperOverride: Color? = nil,
        tap: ((String) -> Void)? = nil
    ) {
        self.piles = piles
        self.phase = phase
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.tap = tap
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let hasTags = !quietStage && !piles.isEmpty && phase != .done && phase != .empty
            let floorY = H * (hasTags ? 0.81 : (quietStage ? 0.86 : 0.885))
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let binX = W - 46
            let rolyX = binX - 74
            let pilesRight = max(stageLeft + 100, rolyX - 64)
            let shown = piles.fitting(pilesRight - stageLeft, slot: 96)
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft, maxX: pilesRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .workshop, reserve: reserve, paperOverride: paperOverride)

                if liveStage {
                    DioramaSKHost(
                        state: WorkshopSKScene.State(piles: piles, phase: phase, reserve: reserve, dark: dark, quiet: quietStage),
                        makeScene: { WorkshopSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTap = tap
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, W: W, H: H, floorY: floorY, stageLeft: stageLeft, binX: binX, rolyX: rolyX, shown: shown, centers: centers)
                }

                // Crisp Retina floor Editorial nameplates beneath each real category pile (hover-only on quiet stage)
                if phase != .done && phase != .empty {
                    if quietStage {
                        if let hoveredID, let pair = zip(shown, centers).first(where: { $0.0.id == hoveredID }) {
                            DioramaNameplate(
                                title: shortName(pair.0.title, limit: 16),
                                detail: pair.0.detail,
                                highlighted: true
                            )
                            .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, floorY - 58))
                        }
                    } else {
                        ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
                            let item = pair.0
                            let cx = pair.1
                            DioramaNameplate(
                                title: shortName(item.title, limit: 14),
                                detail: item.detail,
                                highlighted: item.selected > 0 || hoveredID == item.id
                            )
                            .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 96, in: W), y: min(H - 18.5, floorY + 15.5))
                        }
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, W: CGFloat, H: CGFloat, floorY: CGFloat, stageLeft: CGFloat, binX: CGFloat, rolyX: CGFloat, shown: [SceneItem], centers: [CGFloat]) -> some View {
        let propScale = min(1.0, max(0.68, H / 215.0))
        let anySelected = piles.contains { $0.selected > 0 }
        let binOpen = phase == .moving || phase == .done || anySelected
        let rolyPose: RolyPose = switch phase {
        case .idle: .idle
        case .scanning: .working
        case .found: .discovering
        case .moving: .cleaning
        case .done: .celebrating
        case .empty: .resting
        }

        if shown.isEmpty && phase == .idle {
            let idleCritters: [CastMember] = [.critterFuzz, .critterScrap, .critterCrumb]
            let idleSlots = DioramaLayout.slots(count: idleCritters.count, minX: stageLeft + 12, maxX: max(stageLeft + 120, rolyX - 58))
            ForEach(Array(zip(idleCritters, idleSlots).enumerated()), id: \.offset) { idx, pair in
                if let img = PixelArt.cast(pair.0, dark: dark) {
                    let h: CGFloat = idx == 1 ? 42 : 36
                    GroundedPixelSprite(image: img, height: h)
                        .position(x: pair.1, y: floorY - h / 2)
                }
            }
        }

        if phase != .done && phase != .empty {
            ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
                let item = pair.0
                let cx = pair.1
                let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.44
                let propKind: DioramaProp = idx % 3 == 0 ? .heapLint : idx % 3 == 1 ? .parcelTaped : .crateRam
                let critterKind: CastMember = idx % 3 == 0 ? .critterFuzz : idx % 3 == 1 ? .critterScrap : .critterCrumb
                let heapH: CGFloat = (idx % 3 == 0 ? 40 : 48) * scale * propScale
                let critterH: CGFloat = 30 * min(1.06, 0.8 + scale * 0.25) * propScale
                ZStack(alignment: .bottom) {
                    if let heapImg = PixelArt.prop(propKind, dark: dark) {
                        GroundedPixelSprite(image: heapImg, height: heapH)
                    }
                    if let cImg = PixelArt.cast(critterKind, dark: dark) {
                        Image(decorative: cImg, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                            .frame(height: critterH)
                            .offset(x: idx.isMultiple(of: 2) ? -6 : 6, y: -heapH * 0.68)
                    }
                    if item.selected > 0, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                        Image(decorative: flagImg, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                            .frame(height: 34)
                            .offset(x: 18, y: -heapH * 0.72)
                    }
                }
                .frame(width: 90, height: heapH + critterH + 10, alignment: .bottom)
                .position(x: cx, y: floorY - (heapH + critterH + 10) / 2 + 2)
            }
        }

        if let binImg = PixelArt.prop(binOpen ? .binOpen : .binClosed, dark: dark) {
            let binH: CGFloat = (binOpen ? 64 : 56) * propScale
            GroundedPixelSprite(image: binImg, height: binH)
                .position(x: binX, y: floorY - binH / 2)
        }
        if let rolyImg = PixelArt.roly(rolyPose, dark: dark) {
            let rolyH: CGFloat = 62 * propScale
            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: phase != .found)
                .position(x: rolyX, y: floorY + 4 - rolyH / 2)
        }
    }
}

// MARK: - 3. Uninstall Apps: Interactive 16-bit Departure Station Diorama

public struct InteractiveStationScene: View {
    let packages: [SceneItem]
    let isMoving: Bool
    let tap: ((String, Bool) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        packages: [SceneItem],
        isMoving: Bool,
        tap: ((String, Bool) -> Void)? = nil
    ) {
        self.packages = packages
        self.isMoving = isMoving
        self.tap = tap
    }

    public var body: some View {
        let dark = scheme == .dark
        let leaving = Array(packages.filter { $0.selected > 0 }.prefix(3))

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let g = DioramaLayout.stationGeometry(width: W, height: H)
            let s = min(1.0, max(0.72, H / 196.0))
            let waitingLeft: CGFloat = 94 * s
            let waitingRight = max(waitingLeft + 90, g.platformStepX - 28)
            let waiting = packages.filter { $0.selected == 0 }.fitting(waitingRight - waitingLeft, slot: 80)
            let waitingCenters = DioramaLayout.slots(count: waiting.count, minX: waitingLeft, maxX: waitingRight)
            let halX = g.platformStepX + 26 * s
            let platformLeft = halX + 36 * s
            let platformRight = W - 20
            let leavingCenters = DioramaLayout.slots(count: leaving.count, minX: platformLeft, maxX: max(platformLeft + 44, platformRight))

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .station)

                if liveStage {
                    DioramaSKHost(
                        state: StationSKScene.State(packages: packages, isMoving: isMoving, dark: dark, quiet: quietStage),
                        makeScene: { StationSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTap = tap
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, W: W, H: H, g: g, s: s, waiting: waiting, waitingCenters: waitingCenters, leaving: leaving, leavingCenters: leavingCenters, halX: halX)
                }

                // Subtle editorial affordance tag when platform is empty so Hal & the departure stage are immediately clear
                if !quietStage && liveStage && leaving.isEmpty && !isMoving && !waiting.isEmpty {
                    let tagShape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    Text(verbatim: "CLICK A SUITCASE TO STAGE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(DioramaPalette.tagText(dark, highlighted: false).opacity(0.86))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(DioramaPalette.tagFill(dark, highlighted: false), in: tagShape)
                        .overlay { tagShape.strokeBorder(DioramaPalette.tagBorder(dark, highlighted: false), lineWidth: 1) }
                        .position(x: DioramaLayout.clampedTagX((platformLeft + platformRight) * 0.5, tagWidth: 186, in: W, margin: 16), y: min(H - 18.5, g.platformY + 16))
                        .allowsHitTesting(false)
                }

                // Crisp Retina floor & platform nameplates (hover-only on quiet stage)
                if quietStage {
                    if let hoveredID, let pair = zip(waiting, waitingCenters).first(where: { $0.0.id == hoveredID }) {
                        DioramaNameplate(title: shortName(pair.0.title, limit: 16), detail: pair.0.detail, highlighted: true)
                            .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, g.floorY - 58))
                    } else if let hoveredID, let pair = zip(leaving, leavingCenters).first(where: { $0.0.id == hoveredID }) {
                        DioramaNameplate(title: shortName(pair.0.title, limit: 16), detail: pair.0.detail, highlighted: true)
                            .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, g.platformY - 58))
                    }
                } else {
                    ForEach(Array(zip(waiting, waitingCenters).enumerated()), id: \.element.0.id) { _, pair in
                        DioramaNameplate(
                            title: shortName(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: hoveredID == pair.0.id
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 96, in: W), y: min(H - 18.5, g.floorY + 15.5))
                    }
                    ForEach(Array(zip(leaving, leavingCenters).enumerated()), id: \.element.0.id) { _, pair in
                        DioramaNameplate(
                            title: shortName(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: true
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 96, in: W), y: min(H - 18.5, g.platformY + 19))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, W: CGFloat, H: CGFloat, g: DioramaLayout.StationGeometry, s: CGFloat, waiting: [SceneItem], waitingCenters: [CGFloat], leaving: [SceneItem], leavingCenters: [CGFloat], halX: CGFloat) -> some View {
        let anyLeaving = !leaving.isEmpty || isMoving
        if let rolyImg = PixelArt.roly(isMoving ? .cleaning : anyLeaving ? .discovering : .idle, dark: dark) {
            let rolyH: CGFloat = (54 * s).rounded()
            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: true)
                .position(x: 46 * s, y: g.floorY + 2 - rolyH / 2)
        }
        ForEach(Array(zip(waiting, waitingCenters).enumerated()), id: \.element.0.id) { idx, pair in
            snapshotLuggage(pair.0, idx: idx, cx: pair.1, groundY: g.floorY, onPlatform: false, s: s, dark: dark)
        }
        if let halImg = PixelArt.cast(anyLeaving ? .halWaving : .halIdle, dark: dark) {
            let halH: CGFloat = (76 * s).rounded()
            GroundedPixelSprite(image: halImg, height: halH)
                .position(x: halX, y: g.platformY - halH / 2)
        }
        ForEach(Array(zip(leaving, leavingCenters).enumerated()), id: \.element.0.id) { idx, pair in
            snapshotLuggage(pair.0, idx: idx + 1, cx: pair.1, groundY: g.platformY, onPlatform: true, s: s, dark: dark)
        }
    }

    @ViewBuilder
    private func snapshotLuggage(_ item: SceneItem, idx: Int, cx: CGFloat, groundY: CGFloat, onPlatform: Bool, s: CGFloat, dark: Bool) -> some View {
        let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.36
        let h: CGFloat = (46 * scale * s).rounded()
        let propKind: DioramaProp = idx % 3 == 0 ? .suitcaseCobalt : idx % 3 == 1 ? .suitcaseCoral : .parcelTaped
        ZStack(alignment: .bottom) {
            if let img = PixelArt.prop(propKind, dark: dark) {
                GroundedPixelSprite(image: img, height: h)
            }
            if onPlatform, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                Image(decorative: flagImg, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                    .frame(height: 26 * s)
                    .offset(x: 14 * s, y: -h * 0.78)
            }
        }
        .frame(width: 74 * s, height: h + 14 * s, alignment: .bottom)
        .position(x: cx, y: groundY - (h + 14 * s) / 2 + 2)
    }
}

// MARK: - 4. Disk Usage: Interactive 16-bit Archive Warehouse Diorama

public struct InteractiveWarehouseScene: View {
    let containers: [SceneItem]
    let diskPercent: Double
    let isScanning: Bool
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        containers: [SceneItem],
        diskPercent: Double = 0,
        isScanning: Bool,
        reserve: CGFloat = 0,
        paperOverride: Color? = nil,
        tap: ((String) -> Void)? = nil
    ) {
        self.containers = containers
        self.diskPercent = diskPercent
        self.isScanning = isScanning
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.tap = tap
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let hasTags = !quietStage && !containers.isEmpty
            let floorY = H * (hasTags ? 0.81 : (quietStage ? 0.86 : 0.885))
            let s = min(1.0, max(0.72, H / 210.0))
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let rolyX = W - 48
            let itemsRight = max(stageLeft + 120, rolyX - 60)
            let shown = containers.fitting(itemsRight - stageLeft, slot: 88)
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 52, maxX: itemsRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .warehouse, reserve: reserve, paperOverride: paperOverride)

                if liveStage {
                    DioramaSKHost(
                        state: WarehouseSKScene.State(
                            containers: containers,
                            diskPercent: diskPercent,
                            isScanning: isScanning,
                            reserve: reserve,
                            dark: dark,
                            quiet: quietStage
                        ),
                        makeScene: { WarehouseSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTap = tap
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, floorY: floorY, s: s, stageLeft: stageLeft, rolyX: rolyX, itemsRight: itemsRight, shown: shown, centers: centers)
                }

                // Crisp Retina floor nameplates for scanned folders & files (hover-only on quiet stage)
                if quietStage {
                    if let hoveredID, let pair = zip(shown, centers).first(where: { $0.0.id == hoveredID }) {
                        let isDir = pair.0.extra > 0.5
                        let isSel = pair.0.selected > 0
                        DioramaNameplate(
                            title: shortName(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: true,
                            hint: isDir ? "Open folder →" : (isSel ? "Selected" : "Select file")
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, floorY - 58))
                    }
                } else {
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
                        let item = pair.0
                        let isDir = item.extra > 0.5
                        let isSel = item.selected > 0
                        let isHov = hoveredID == item.id
                        DioramaNameplate(
                            title: shortName(item.title, limit: 13),
                            detail: item.detail,
                            highlighted: isSel || isHov,
                            hint: isHov ? (isDir ? "Open folder →" : (isSel ? "Selected" : "Select file")) : nil
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 92, in: W), y: min(H - 18.5, floorY + 15.5))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, floorY: CGFloat, s: CGFloat, stageLeft: CGFloat, rolyX: CGFloat, itemsRight: CGFloat, shown: [SceneItem], centers: [CGFloat]) -> some View {
        if shown.isEmpty {
            let count = DioramaLayout.crateStackCount(memoryPercent: diskPercent)
            let previewSlots = DioramaLayout.slots(count: max(2, min(4, count)), minX: stageLeft + 52, maxX: itemsRight)
            ForEach(Array(previewSlots.enumerated()), id: \.offset) { idx, cx in
                let isCrate = idx != previewSlots.count - 1
                let h: CGFloat = (isCrate ? (50 + CGFloat(idx % 2) * 14) : 52) * s
                if let img = PixelArt.prop(isCrate ? .warehouseCrate : .fileJar, dark: dark) {
                    GroundedPixelSprite(image: img, height: h)
                        .position(x: cx, y: floorY - h / 2)
                }
            }
            if let ottImg = PixelArt.cast(isScanning ? .ottilieSearching : .ottilieIdle, dark: dark) {
                let ottH: CGFloat = 52 * s
                GroundedPixelSprite(image: ottImg, height: ottH)
                    .position(x: stageLeft + 26, y: floorY + 5 - ottH / 2)
            }
        } else {
            ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
                let item = pair.0
                let isDir = item.extra > 0.5
                let scale = 0.64 + CGFloat(item.weight.squareRoot()) * 0.44
                let h: CGFloat = ((isDir ? 56 : 52) * scale * s).rounded()
                ZStack(alignment: .bottom) {
                    if let img = PixelArt.prop(isDir ? .warehouseCrate : .fileJar, dark: dark) {
                        GroundedPixelSprite(image: img, height: h)
                    }
                    if item.selected > 0, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                        Image(decorative: flagImg, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                            .frame(height: 28)
                            .offset(x: 16, y: -h * 0.78)
                    }
                }
                .frame(width: 82, height: h + 16, alignment: .bottom)
                .position(x: pair.1, y: floorY - (h + 16) / 2 + 2)
            }
            if let ottImg = PixelArt.cast(isScanning ? .ottilieSearching : .ottilieIdle, dark: dark) {
                let ottH: CGFloat = 46 * s
                let ottX = max(stageLeft + 24, (centers.first ?? stageLeft + 54) - 52)
                GroundedPixelSprite(image: ottImg, height: ottH)
                    .position(x: ottX, y: floorY + 4 - ottH / 2)
            }
        }

        if let rolyImg = PixelArt.roly(isScanning ? .working : .idle, dark: dark) {
            let rolyH: CGFloat = 56 * s
            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: false)
                .position(x: rolyX, y: floorY + 4 - rolyH / 2)
        }
    }
}

// MARK: - 5. Processes: Interactive 16-bit Control Room Boiler Diorama

public struct InteractiveControlRoomScene: View {
    let machines: [SceneItem]
    let activeID: String?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        machines: [SceneItem],
        activeID: String? = nil,
        tap: ((String) -> Void)? = nil
    ) {
        self.machines = machines
        self.activeID = activeID
        self.tap = tap
    }

    public var body: some View {
        let dark = scheme == .dark
        let shown = Array(machines.prefix(4))

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let floorY = H * (quietStage ? 0.85 : 0.81)
            let s = min(1.0, max(0.72, H / 194.0))
            let voltX: CGFloat = 54
            let rolyX = W - 50
            let boilersLeft = voltX + 64
            let boilersRight = max(boilersLeft + 140, rolyX - 64)
            let centers = DioramaLayout.slots(count: shown.count, minX: boilersLeft, maxX: boilersRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .control)

                if liveStage {
                    DioramaSKHost(
                        state: ControlRoomSKScene.State(machines: machines, activeID: activeID, dark: dark, quiet: quietStage),
                        makeScene: { ControlRoomSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTap = tap
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, floorY: floorY, s: s, voltX: voltX, rolyX: rolyX, shown: shown, centers: centers)
                }

                // Subtle editorial affordance tag so users know boilers are live CPU filters
                if !quietStage && liveStage && !shown.isEmpty {
                    let tagShape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    Text(verbatim: activeID == nil ? "TOP CPU · CLICK A BOILER TO FILTER" : "FILTERED · CLICK AGAIN TO CLEAR")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(DioramaPalette.tagText(dark, highlighted: false).opacity(0.86))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(DioramaPalette.tagFill(dark, highlighted: false), in: tagShape)
                        .overlay { tagShape.strokeBorder(DioramaPalette.tagBorder(dark, highlighted: false), lineWidth: 1) }
                        .padding(.leading, 14)
                        .padding(.top, 10)
                        .allowsHitTesting(false)
                }

                // Crisp Retina floor nameplates for top-4 app boilers (hover-only on quiet stage)
                if quietStage {
                    if let hoveredID, let pair = zip(shown, centers).first(where: { $0.0.id == hoveredID }) {
                        let isActive = activeID == pair.0.id
                        DioramaNameplate(
                            title: shortName(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: true,
                            hint: isActive ? "Clear filter" : "Filter app"
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, floorY - 58))
                    }
                } else {
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
                        let item = pair.0
                        let isActive = activeID == item.id
                        let isHov = hoveredID == item.id
                        let isHot = item.weight >= 0.50 || (idx == 0 && item.weight >= 0.35)
                        DioramaNameplate(
                            title: shortName(item.title, limit: 14),
                            detail: item.detail,
                            highlighted: isActive || isHov || isHot,
                            hint: isHov ? (isActive ? "Clear filter" : "Filter app") : nil
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 108, in: W), y: min(H - 18.5, floorY + 15.5))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, floorY: CGFloat, s: CGFloat, voltX: CGFloat, rolyX: CGFloat, shown: [SceneItem], centers: [CGFloat]) -> some View {
        let busiest = shown.first?.weight ?? 0
        if let voltImg = PixelArt.cast(busiest >= 0.65 ? .voltAlarmed : .voltCalm, dark: dark) {
            let voltH: CGFloat = (60 * s).rounded()
            GroundedPixelSprite(image: voltImg, height: voltH)
                .position(x: voltX, y: floorY + 3 - voltH / 2)
        }
        ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
            let item = pair.0
            let isHot = item.weight >= 0.50 || (idx == 0 && item.weight >= 0.35)
            let h: CGFloat = ((64 + CGFloat(item.extra.squareRoot()) * 20) * s).rounded()
            let plumeH: CGFloat = 34 + CGFloat(min(max(item.weight, 0), 1)) * 14
            ZStack(alignment: .bottom) {
                if let bImg = PixelArt.prop(isHot ? .boilerHot : .boilerCool, dark: dark) {
                    GroundedPixelSprite(image: bImg, height: h) { sz in
                        BoilerLiveOverlay(cpuFraction: item.weight, memoryFraction: item.extra, isHot: isHot, size: sz, seed: idx)
                    }
                }
                PixelSteamPuffs(intensity: item.weight, dark: dark, seed: idx + 3)
                    .offset(x: 3.5, y: -(h - 2))
            }
            .frame(width: 82, height: h + plumeH, alignment: .bottom)
            .position(x: pair.1, y: floorY - (h + plumeH) / 2 + 2)
        }
        if let rolyImg = PixelArt.roly(busiest >= 0.85 ? .worried : .idle, dark: dark) {
            let rolyH: CGFloat = (56 * s).rounded()
            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: false)
                .position(x: rolyX, y: floorY + 3 - rolyH / 2)
        }
    }
}

private func shortName(_ text: String, limit: Int) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count > limit else { return trimmed }
    return String(trimmed.prefix(limit - 1)) + "…"
}
