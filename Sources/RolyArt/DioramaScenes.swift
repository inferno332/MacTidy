// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

// MARK: - 1. Overview: Interactive 16-bit Office Diorama

/// Interactive areas inside Roly's Overview Office so clicking a real prop jumps straight to the
/// relevant page or triggers Roly's reaction.
public enum OfficePart: String, Sendable {
    case cpu
    case memory
    case disk
    case roly
}

/// Full-bleed layered 16-bit Office diorama: empty torn-paper workshop backdrop on the right,
/// populated live with the Mac workstation (CPU needle + steam), 1–5 stacked wooden RAM crates
/// (tilting as memory gets tight), the 3-drawer Disk filing cabinet (closed or overflowing),
/// and Roly dynamically stationed beside whichever component is under strain.
public struct InteractiveOfficeScene: View {
    let cpu: Double
    let memory: Double
    let disk: Double
    let labels: [(String, String)]
    let mood: OfficeMood
    let reserve: CGFloat
    let paperOverride: Color?
    let onSelectPart: ((OfficePart) -> Void)?

    @State private var hovered: OfficePart?
    @State private var rolyReaction: Int = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        cpu: Double,
        memory: Double,
        disk: Double,
        labels: [(String, String)],
        mood: OfficeMood,
        reserve: CGFloat,
        paperOverride: Color? = nil,
        onSelectPart: ((OfficePart) -> Void)? = nil
    ) {
        self.cpu = cpu
        self.memory = memory
        self.disk = disk
        self.labels = labels
        self.mood = mood
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.onSelectPart = onSelectPart
    }

    public var body: some View {
        let dark = scheme == .dark
        let crates = DioramaLayout.crateStackCount(memoryPercent: memory)
        let isTight = mood == .crowded || memory >= 80
        let leanDeg = DioramaLayout.crateLeanDegrees(memoryPercent: memory, isTight: isTight)
        let diskFull = mood == .stuffed || disk >= 82
        let cpuFrac = min(max(cpu / 100.0, 0), 1)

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

            // Three grounded prop anchors strictly inside the wooden workshop floor
            let ramX = stageLeft + span * 0.11
            let macX = stageLeft + span * 0.58
            let diskX = stageLeft + span * 0.88
            let rolyPlacement = rolyPosition(mood: mood, ramX: ramX, macX: macX, diskX: diskX, scale: s)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .office, reserve: reserve, paperOverride: paperOverride)

                // 1. Memory crate stack (1...5 real pixel wooden crates, leaning when tight)
                if let crateImg = PixelArt.prop(.crateRam, dark: dark) {
                    let crateH: CGFloat = (28 * s).rounded()
                    let stepH: CGFloat = (20 * s).rounded()
                    let stackH = crateH + CGFloat(crates - 1) * stepH
                    InteractiveDioramaHotspot(
                        label: labelPair(at: 1, fallbackTitle: "Memory"),
                        hint: "Open Processes",
                        isHovered: hovered == .memory,
                        setHovered: { hovered = $0 ? .memory : (hovered == .memory ? nil : hovered) },
                        onTap: { _ in onSelectPart?(.memory) }
                    ) {
                        ZStack(alignment: .bottom) {
                            Ellipse()
                                .fill(Color.black.opacity(dark ? 0.44 : 0.22))
                                .frame(width: 44 * s, height: max(5, 8 * s))
                                .offset(y: 3 * s)
                            ForEach(0..<crates, id: \.self) { k in
                                let stepX = CGFloat(k * k) * CGFloat(leanDeg) * 0.15 * s + (k.isMultiple(of: 2) ? 0 : -1.5 * s)
                                let stepY = -CGFloat(k) * stepH
                                let rot = Double(k) * leanDeg * 0.35
                                Image(decorative: crateImg, scale: 1)
                                    .resizable()
                                    .interpolation(.none)
                                    .aspectRatio(contentMode: .fit)
                                    .frame(height: crateH)
                                    .rotationEffect(.degrees(rot), anchor: .bottom)
                                    .offset(x: stepX, y: stepY + (hovered == .memory && !reduceMotion ? -3 : 0))
                            }
                        }
                        .frame(width: 60 * s, height: stackH + 12 * s, alignment: .bottom)
                    }
                    .position(x: ramX, y: floorY - (stackH + 12 * s) / 2)
                }

                // 2. Mac Workstation Machine (CPU trace + live pixel steam puffs)
                if let macImg = PixelArt.prop(.macMachine, dark: dark) {
                    let macH: CGFloat = (90 * s).rounded()
                    InteractiveDioramaHotspot(
                        label: labelPair(at: 0, fallbackTitle: "CPU"),
                        hint: "Open Processes",
                        isHovered: hovered == .cpu,
                        setHovered: { hovered = $0 ? .cpu : (hovered == .cpu ? nil : hovered) },
                        onTap: { _ in onSelectPart?(.cpu) }
                    ) {
                        ZStack(alignment: .topTrailing) {
                            GroundedPixelSprite(
                                image: macImg,
                                height: macH,
                                isHovered: hovered == .cpu,
                                reaction: mood == .hot ? 1 : 0
                            )
                            PixelSteamPuffs(intensity: mood == .hot ? max(cpuFrac, 0.85) : cpuFrac, dark: dark)
                                .offset(x: -5 * s, y: -20 * s)
                        }
                    }
                    .position(x: macX, y: floorY - macH / 2)
                }

                // 3. Disk Filing Cabinet (closed vs overflowing papers)
                if let cabImg = PixelArt.prop(diskFull ? .cabinetOverflow : .cabinetClosed, dark: dark) {
                    let cabH: CGFloat = (98 * s).rounded()
                    InteractiveDioramaHotspot(
                        label: labelPair(at: 2, fallbackTitle: "Disk"),
                        hint: "Open Disk Usage",
                        isHovered: hovered == .disk,
                        setHovered: { hovered = $0 ? .disk : (hovered == .disk ? nil : hovered) },
                        onTap: { _ in onSelectPart?(.disk) }
                    ) {
                        GroundedPixelSprite(
                            image: cabImg,
                            height: cabH,
                            isHovered: hovered == .disk,
                            reaction: diskFull ? 1 : 0
                        )
                    }
                    .position(x: diskX, y: floorY - cabH / 2)
                }

                // 4. Roly (foreground, reacting dynamically to whichever part is under strain)
                if let rolyImg = PixelArt.roly(rolyPlacement.pose, dark: dark) {
                    let rolyH: CGFloat = (64 * s).rounded()
                    let isWorking = rolyPlacement.pose == .working && !reduceMotion
                    InteractiveDioramaHotspot(
                        label: "Roly",
                        hint: "Check Mac status",
                        isHovered: hovered == .roly,
                        setHovered: { hovered = $0 ? .roly : (hovered == .roly ? nil : hovered) },
                        onTap: { _ in
                            rolyReaction += 1
                            onSelectPart?(.roly)
                        }
                    ) {
                        Group {
                            if isWorking {
                                TimelineView(.periodic(from: .now, by: 1.0 / 5.0)) { ctx in
                                    let bob: CGFloat = Int(ctx.date.timeIntervalSinceReferenceDate * 5.0).isMultiple(of: 2) ? 0 : -2
                                    GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: rolyPlacement.facingLeft, isHovered: hovered == .roly, reaction: rolyReaction)
                                        .offset(y: bob)
                                }
                            } else {
                                GroundedPixelSprite(
                                    image: rolyImg,
                                    height: rolyH,
                                    facingLeft: rolyPlacement.facingLeft,
                                    isHovered: hovered == .roly,
                                    reaction: rolyReaction + mood.rawValue
                                )
                            }
                        }
                    }
                    .position(x: rolyPlacement.x, y: floorY + 10 * s - rolyH / 2)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: mood)
                }

                // 5. Crisp floating hover plaque (zero clutter when at rest, exact real numbers on hover)
                if let hovered {
                    let (title, detail, tagX, tagY) = hoverTag(for: hovered, ramX: ramX, macX: macX, diskX: diskX, rolyX: rolyPlacement.x, floorY: floorY, scale: s)
                    let estWidth = max(124, CGFloat(max(title.count, detail.count)) * 6.6 + 22)
                    DioramaNameplate(title: title, detail: detail, highlighted: true)
                        .position(x: DioramaLayout.clampedTagX(tagX, tagWidth: estWidth, in: W, margin: 12), y: max(22, tagY))
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    private func rolyPosition(mood: OfficeMood, ramX: CGFloat, macX: CGFloat, diskX: CGFloat, scale s: CGFloat) -> (x: CGFloat, pose: RolyPose, facingLeft: Bool) {
        switch mood {
        case .crowded:
            return (ramX + 46 * s, .worried, true)
        case .hot:
            return (macX - 56 * s, .worried, false)
        case .stuffed:
            return (diskX - 50 * s, .cleaning, false)
        case .checking:
            return (macX - 48 * s, .working, false)
        case .alarmed:
            return (macX - 50 * s, .worried, false)
        case .curious:
            return (macX - 48 * s, .discovering, false)
        case .calm:
            return ((ramX + macX) * 0.48, .idle, false)
        }
    }

    private func labelPair(at index: Int, fallbackTitle: String) -> String {
        guard labels.indices.contains(index) else { return fallbackTitle }
        return "\(labels[index].0) \(labels[index].1)"
    }

    private func hoverTag(for part: OfficePart, ramX: CGFloat, macX: CGFloat, diskX: CGFloat, rolyX: CGFloat, floorY: CGFloat, scale s: CGFloat) -> (String, String, CGFloat, CGFloat) {
        switch part {
        case .cpu:
            let val = labels.indices.contains(0) ? labels[0].1 : "\(Int(cpu.rounded()))%"
            return (labels.indices.contains(0) ? labels[0].0 : "CPU", "\(val) · → Processes", macX, floorY - 114 * s)
        case .memory:
            let val = labels.indices.contains(1) ? labels[1].1 : "\(Int(memory.rounded()))%"
            return (labels.indices.contains(1) ? labels[1].0 : "Memory", "\(val) · → Processes", ramX, floorY - 116 * s)
        case .disk:
            let val = labels.indices.contains(2) ? labels[2].1 : "\(Int(disk.rounded()))%"
            return (labels.indices.contains(2) ? labels[2].0 : "Disk", "\(val) · → Disk Usage", diskX, floorY - 120 * s)
        case .roly:
            return ("Roly", moodCaption, rolyX, floorY - 72 * s)
        }
    }

    private var moodCaption: String {
        switch mood {
        case .calm: "All clear · Click to inspect"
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

/// Full-bleed 16-bit Clean Up Workshop: sunlit/night-lit pegboard workshop with real pixel clutter
/// mounds & crates scaled by each category's real byte weight, crowned by 3 distinct pixel clutter
/// critters (`fuzz`, `scrap`, `crumb`) and terracotta selection flags, plus Roly and the red bin.
public struct InteractiveWorkshopScene: View {
    let piles: [SceneItem]
    let phase: WorkshopScene.Phase
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @State private var reaction: Int = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let hasTags = !piles.isEmpty && phase != .done && phase != .empty
            let floorY = H * (hasTags ? 0.835 : 0.885)
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let binX = W - 46
            let rolyX = binX - 74
            let pilesRight = max(stageLeft + 100, rolyX - 64)
            let shown = piles.fitting(pilesRight - stageLeft, slot: 96)
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft, maxX: pilesRight)
            let propScale = min(1.0, max(0.68, H / 215.0))

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .workshop, reserve: reserve, paperOverride: paperOverride)

                // Idle / pre-scan playful clutter critters peeking on the empty floor
                if shown.isEmpty && phase == .idle {
                    let idleCritters: [CastMember] = [.critterFuzz, .critterScrap, .critterCrumb]
                    let idleSlots = DioramaLayout.slots(count: idleCritters.count, minX: stageLeft + 12, maxX: max(stageLeft + 120, rolyX - 58))
                    ForEach(Array(zip(idleCritters, idleSlots).enumerated()), id: \.offset) { idx, pair in
                        if let img = PixelArt.cast(pair.0, dark: dark) {
                            let id = "idle-\(idx)"
                            let h: CGFloat = idx == 1 ? 42 : 36
                            InteractiveDioramaHotspot(
                                label: "Workshop clutter",
                                hint: "Scan Mac to find clutter",
                                isHovered: hoveredID == id,
                                setHovered: { hoveredID = $0 ? id : (hoveredID == id ? nil : hoveredID) },
                                onTap: { _ in
                                    reaction += 1
                                    tap?("scan")
                                }
                            ) {
                                GroundedPixelSprite(image: img, height: h, isHovered: hoveredID == id, reaction: reaction)
                            }
                            .position(x: pair.1, y: floorY - h / 2)
                        }
                    }
                }

                // Real byte-scaled clutter heaps + critters + terracotta selection flags
                if phase != .done && phase != .empty {
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
                        let item = pair.0
                        let cx = pair.1
                        let isSel = item.selected > 0
                        let isHov = hoveredID == item.id
                        let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.44
                        let propKind: DioramaProp = switch idx % 3 {
                        case 0: .heapLint
                        case 1: .parcelTaped
                        default: .crateRam
                        }
                        let critterKind: CastMember = switch idx % 3 {
                        case 0: .critterFuzz
                        case 1: .critterScrap
                        default: .critterCrumb
                        }
                        let heapH: CGFloat = (idx % 3 == 0 ? 40 : 48) * scale * propScale
                        let critterH: CGFloat = 30 * min(1.06, 0.8 + scale * 0.25) * propScale

                        InteractiveDioramaHotspot(
                            label: "\(item.title), \(item.detail)",
                            hint: isSel ? "Selected. Click to deselect category" : "Click to select category",
                            isHovered: isHov,
                            setHovered: { hoveredID = $0 ? item.id : (hoveredID == item.id ? nil : hoveredID) },
                            onTap: { _ in
                                reaction += 1
                                tap?(item.id)
                            }
                        ) {
                            ZStack(alignment: .bottom) {
                                if let heapImg = PixelArt.prop(propKind, dark: dark) {
                                    GroundedPixelSprite(image: heapImg, height: heapH, isHovered: isHov)
                                }
                                if let cImg = PixelArt.cast(critterKind, dark: dark) {
                                    Image(decorative: cImg, scale: 1)
                                        .resizable()
                                        .interpolation(.none)
                                        .aspectRatio(contentMode: .fit)
                                        .frame(height: critterH)
                                        .offset(x: idx.isMultiple(of: 2) ? -6 : 6, y: -heapH * 0.68 + (isHov && !reduceMotion ? -6 : 0))
                                }
                                if isSel, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                                    Image(decorative: flagImg, scale: 1)
                                        .resizable()
                                        .interpolation(.none)
                                        .aspectRatio(contentMode: .fit)
                                        .frame(height: 36)
                                        .offset(x: 18, y: -heapH * 0.72)
                                }
                            }
                            .frame(width: 90, height: heapH + critterH + 10, alignment: .bottom)
                        }
                        .position(x: cx, y: floorY - (heapH + critterH + 10) / 2 + 2)

                        // Floor Editorial nameplate directly beneath each real category pile
                        DioramaNameplate(
                            title: shortName(item.title, limit: 14),
                            detail: item.detail,
                            highlighted: isSel || isHov
                        )
                        .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 96, in: W), y: min(H - 14, floorY + 17))
                    }
                }

                // Red workshop trash bin
                if let binImg = PixelArt.prop(binOpen ? .binOpen : .binClosed, dark: dark) {
                    let binH: CGFloat = (binOpen ? 64 : 56) * propScale
                    GroundedPixelSprite(image: binImg, height: binH)
                        .position(x: binX, y: floorY - binH / 2)
                        .allowsHitTesting(false)
                }

                // Roly (patrols while scanning, cleans while moving, reacts on pile toggle)
                if let rolyImg = PixelArt.roly(rolyPose, dark: dark) {
                    let rolyH: CGFloat = 62 * propScale
                    let loops = (phase == .scanning || phase == .moving) && !reduceMotion
                    Group {
                        if loops {
                            TimelineView(.periodic(from: .now, by: 1.0 / 5.0)) { ctx in
                                let t = ctx.date.timeIntervalSinceReferenceDate
                                let step = Int(t * 5.0)
                                let patrol = phase == .scanning ? CGFloat(sin(t * 1.1)) * min(46, (pilesRight - stageLeft) * 0.25) : CGFloat(step % 2 == 0 ? 0 : 4)
                                GroundedPixelSprite(
                                    image: rolyImg,
                                    height: rolyH,
                                    facingLeft: phase == .scanning ? cos(t * 1.1) < 0 : false,
                                    reaction: reaction
                                )
                                .offset(x: patrol, y: step.isMultiple(of: 2) ? 0 : -2)
                            }
                        } else {
                            GroundedPixelSprite(
                                image: rolyImg,
                                height: rolyH,
                                facingLeft: phase == .found,
                                reaction: reaction + (phase == .done ? 10 : 0)
                            )
                        }
                    }
                    .position(x: rolyX, y: floorY + 4 - rolyH / 2)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }
}

// MARK: - 3. Uninstall Apps: Interactive 16-bit Departure Station Diorama

/// Full-bleed 16-bit Departure Station: largest apps wait on the left wooden floor as real
/// pixel suitcases & taped parcels sized by real GB; selected apps stand up on the raised right
/// departure platform under the arrow sign while Hal the heron porter raises his yellow flag!
public struct InteractiveStationScene: View {
    let packages: [SceneItem]
    let isMoving: Bool
    let tap: ((String, Bool) -> Void)?

    @State private var hoveredID: String?
    @State private var reaction: Int = 0
    @Environment(\.colorScheme) private var scheme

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
        let anyLeaving = !leaving.isEmpty || isMoving

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let g = DioramaLayout.stationGeometry(width: W, height: H)
            let floorY = g.floorY
            let platformY = g.platformY
            let platformX = g.platformStepX
            let s = min(1.0, max(0.72, H / 196.0))
            let rolyX: CGFloat = 46 * s
            let waitingLeft: CGFloat = 94 * s
            let waitingRight = max(waitingLeft + 90, platformX - 28)
            let waiting = packages.filter { $0.selected == 0 }.fitting(waitingRight - waitingLeft, slot: 80)
            let waitingCenters = DioramaLayout.slots(count: waiting.count, minX: waitingLeft, maxX: waitingRight)

            let halX = platformX + 26 * s
            let platformLeft = halX + 36 * s
            let platformRight = W - 20
            let leavingCenters = DioramaLayout.slots(count: leaving.count, minX: platformLeft, maxX: max(platformLeft + 44, platformRight))

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .station)

                // Roly inspecting waiting luggage on left
                if let rolyImg = PixelArt.roly(isMoving ? .cleaning : anyLeaving ? .discovering : .idle, dark: dark) {
                    let rolyH: CGFloat = (54 * s).rounded()
                    GroundedPixelSprite(image: rolyImg, height: rolyH, reaction: reaction)
                        .position(x: rolyX, y: floorY + 2 - rolyH / 2)
                        .allowsHitTesting(false)
                }

                // Waiting apps on the wooden station floor
                ForEach(Array(zip(waiting, waitingCenters).enumerated()), id: \.element.0.id) { idx, pair in
                    luggageView(item: pair.0, idx: idx, cx: pair.1, groundY: floorY, onPlatform: false, scaleFactor: s, W: W, H: H, dark: dark)
                }

                // Hal the Heron Porter at the edge of the raised departure platform (below the golden → sign)
                if let halImg = PixelArt.cast(anyLeaving ? .halWaving : .halIdle, dark: dark) {
                    let halH: CGFloat = (76 * s).rounded()
                    GroundedPixelSprite(image: halImg, height: halH, reaction: anyLeaving ? reaction + 1 : 0)
                        .position(x: halX, y: platformY - halH / 2)
                        .allowsHitTesting(false)
                }

                // Selected apps queued up on the departure platform
                ForEach(Array(zip(leaving, leavingCenters).enumerated()), id: \.element.0.id) { idx, pair in
                    luggageView(item: pair.0, idx: idx + 1, cx: pair.1, groundY: platformY, onPlatform: true, scaleFactor: s, W: W, H: H, dark: dark)
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func luggageView(item: SceneItem, idx: Int, cx: CGFloat, groundY: CGFloat, onPlatform: Bool, scaleFactor s: CGFloat, W: CGFloat, H: CGFloat, dark: Bool) -> some View {
        let isHov = hoveredID == item.id
        let scale = 0.68 + CGFloat(item.weight.squareRoot()) * 0.36
        let h: CGFloat = (46 * scale * s).rounded()
        let propKind: DioramaProp = switch idx % 3 {
        case 0: .suitcaseCobalt
        case 1: .suitcaseCoral
        default: .parcelTaped
        }

        InteractiveDioramaHotspot(
            label: "\(item.title), \(item.detail)",
            hint: onPlatform ? "Queued for uninstall. Click to inspect" : "Click to select app, Command-click to add to batch",
            isHovered: isHov,
            setHovered: { hoveredID = $0 ? item.id : (hoveredID == item.id ? nil : hoveredID) },
            onTap: { cmd in
                reaction += 1
                tap?(item.id, cmd)
            }
        ) {
            ZStack(alignment: .bottom) {
                if let img = PixelArt.prop(propKind, dark: dark) {
                    GroundedPixelSprite(image: img, height: h, isHovered: isHov, reaction: onPlatform ? reaction : 0)
                }
                if onPlatform, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                    Image(decorative: flagImg, scale: 1)
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 26 * s)
                        .offset(x: 14 * s, y: -h * 0.78)
                }
            }
            .frame(width: 74 * s, height: h + 14 * s, alignment: .bottom)
        }
        .position(x: cx, y: groundY - (h + 14 * s) / 2 + 2)

        DioramaNameplate(
            title: shortName(item.title, limit: 12),
            detail: item.detail,
            highlighted: onPlatform || isHov
        )
        .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 86, in: W), y: min(H - 14, groundY + (onPlatform ? 22 : 16)))
    }
}

// MARK: - 4. Disk Usage: Interactive 16-bit Archive Warehouse Diorama

/// Full-bleed 16-bit Archive Warehouse: folders stand as heavy stamped wooden crates and large
/// files as glass/steel canisters sized by real byte share, with Ottilie the archivist snail
/// inspecting the heaviest item and Roly supervising.
public struct InteractiveWarehouseScene: View {
    let containers: [SceneItem]
    let diskPercent: Double
    let isScanning: Bool
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @State private var reaction: Int = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            let hasTags = !containers.isEmpty
            let floorY = H * (hasTags ? 0.835 : 0.885)
            let s = min(1.0, max(0.72, H / 210.0))
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let rolyX = W - 48
            let itemsRight = max(stageLeft + 120, rolyX - 60)
            let shown = containers.fitting(itemsRight - stageLeft, slot: 88)
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 52, maxX: itemsRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .warehouse, reserve: reserve, paperOverride: paperOverride)

                // Start state (before scanning a specific folder): live Macintosh HD fullness crates + Ottilie
                if shown.isEmpty {
                    let count = DioramaLayout.crateStackCount(memoryPercent: diskPercent)
                    let previewSlots = DioramaLayout.slots(count: max(2, min(4, count)), minX: stageLeft + 52, maxX: itemsRight)
                    ForEach(Array(previewSlots.enumerated()), id: \.offset) { idx, cx in
                        let isCrate = idx != previewSlots.count - 1
                        let h: CGFloat = (isCrate ? (50 + CGFloat(idx % 2) * 14) : 52) * s
                        if let img = PixelArt.prop(isCrate ? .warehouseCrate : .fileJar, dark: dark) {
                            GroundedPixelSprite(image: img, height: h)
                                .position(x: cx, y: floorY - h / 2)
                                .allowsHitTesting(false)
                        }
                    }

                    if let ottImg = PixelArt.cast(isScanning ? .ottilieSearching : .ottilieIdle, dark: dark) {
                        let ottH: CGFloat = 52 * s
                        GroundedPixelSprite(image: ottImg, height: ottH)
                            .position(x: stageLeft + 26, y: floorY + 5 - ottH / 2)
                            .allowsHitTesting(false)
                    }
                } else {
                    // Real scanned folder contents: folders as crates, files as jars
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
                        let item = pair.0
                        let cx = pair.1
                        let isDir = item.extra > 0.5
                        let isSel = item.selected > 0
                        let isHov = hoveredID == item.id
                        let scale = 0.64 + CGFloat(item.weight.squareRoot()) * 0.44
                        let h: CGFloat = ((isDir ? 56 : 52) * scale * s).rounded()

                        InteractiveDioramaHotspot(
                            label: "\(item.title), \(item.detail)",
                            hint: isDir ? "Click to open folder" : "Click to select file",
                            isHovered: isHov,
                            setHovered: { hoveredID = $0 ? item.id : (hoveredID == item.id ? nil : hoveredID) },
                            onTap: { _ in
                                reaction += 1
                                tap?(item.id)
                            }
                        ) {
                            ZStack(alignment: .bottom) {
                                if let img = PixelArt.prop(isDir ? .warehouseCrate : .fileJar, dark: dark) {
                                    GroundedPixelSprite(image: img, height: h, isHovered: isHov)
                                }
                                if isSel, let flagImg = PixelArt.prop(.flagTerracotta, dark: dark) {
                                    Image(decorative: flagImg, scale: 1)
                                        .resizable()
                                        .interpolation(.none)
                                        .aspectRatio(contentMode: .fit)
                                        .frame(height: 30)
                                        .offset(x: 16, y: -h * 0.78)
                                }
                            }
                            .frame(width: 82, height: h + 16, alignment: .bottom)
                        }
                        .position(x: cx, y: floorY - (h + 16) / 2 + 2)

                        DioramaNameplate(
                            title: shortName(item.title, limit: 13),
                            detail: item.detail,
                            highlighted: isSel || isHov,
                            hint: isHov ? (isDir ? "Open folder →" : (isSel ? "Selected" : "Select file")) : nil
                        )
                        .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 92, in: W), y: min(H - 14, floorY + 17))
                    }

                    // Ottilie the archivist snail right beside the heaviest container (index 0)
                    if let ottImg = PixelArt.cast(isScanning ? .ottilieSearching : .ottilieIdle, dark: dark) {
                        let ottH: CGFloat = 46 * s
                        let ottX = max(stageLeft + 24, (centers.first ?? stageLeft + 54) - 52)
                        GroundedPixelSprite(image: ottImg, height: ottH, reaction: reaction)
                            .position(x: ottX, y: floorY + 4 - ottH / 2)
                            .allowsHitTesting(false)
                    }
                }

                // Roly supervising on the right
                if let rolyImg = PixelArt.roly(isScanning ? .working : .idle, dark: dark) {
                    let rolyH: CGFloat = 56 * s
                    Group {
                        if isScanning && !reduceMotion {
                            TimelineView(.periodic(from: .now, by: 1.0 / 5.0)) { ctx in
                                let bob: CGFloat = Int(ctx.date.timeIntervalSinceReferenceDate * 5.0).isMultiple(of: 2) ? 0 : -2
                                GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: true)
                                    .offset(y: bob)
                            }
                        } else {
                            GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: true, reaction: reaction)
                        }
                    }
                    .position(x: rolyX, y: floorY + 4 - rolyH / 2)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }
}

// MARK: - 5. Processes: Interactive 16-bit Control Room Boiler Diorama

/// Full-bleed 16-bit Boiler Control Room: the busiest apps run as riveted copper/slate steam
/// boilers whose height reflects real memory, live pressure-gauge needle tracks real CPU %, and
/// chimneys puff stepped 16-bit steam. Volt the frog engineer stands on watch beside the hottest
/// boiler; clicking any boiler filters/highlights that app in the process list below!
public struct InteractiveControlRoomScene: View {
    let machines: [SceneItem]
    let activeID: String?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @State private var reaction: Int = 0
    @Environment(\.colorScheme) private var scheme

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
        let busiest = shown.first?.weight ?? 0
        let voltAlarmed = busiest >= 0.65

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let floorY = H * 0.835
            let s = min(1.0, max(0.72, H / 194.0))
            let voltX: CGFloat = 54
            let rolyX = W - 50
            let boilersLeft = voltX + 64
            let boilersRight = max(boilersLeft + 140, rolyX - 64)
            let centers = DioramaLayout.slots(count: shown.count, minX: boilersLeft, maxX: boilersRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .control)

                // Volt the Frog Engineer on watch on the left
                if let voltImg = PixelArt.cast(voltAlarmed ? .voltAlarmed : .voltCalm, dark: dark) {
                    let voltH: CGFloat = (60 * s).rounded()
                    GroundedPixelSprite(image: voltImg, height: voltH, reaction: voltAlarmed ? 1 : reaction)
                        .position(x: voltX, y: floorY + 3 - voltH / 2)
                        .allowsHitTesting(false)
                }

                // Live CPU/RAM steam boilers
                ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
                    let item = pair.0
                    let cx = pair.1
                    let isActive = activeID == item.id
                    let isHov = hoveredID == item.id
                    let isHot = item.weight >= 0.50 || (idx == 0 && item.weight >= 0.35)
                    let h: CGFloat = ((64 + CGFloat(item.extra.squareRoot()) * 20) * s).rounded()

                    InteractiveDioramaHotspot(
                        label: "\(item.title), \(item.detail)",
                        hint: isActive ? "Filtered. Click to show all processes" : "Click to filter this app",
                        isHovered: isHov,
                        setHovered: { hoveredID = $0 ? item.id : (hoveredID == item.id ? nil : hoveredID) },
                        onTap: { _ in
                            reaction += 1
                            tap?(item.id)
                        }
                    ) {
                        ZStack(alignment: .top) {
                            if let bImg = PixelArt.prop(isHot ? .boilerHot : .boilerCool, dark: dark) {
                                let w = (h * CGFloat(bImg.width) / max(CGFloat(bImg.height), 1)).rounded()
                                ZStack(alignment: .bottom) {
                                    GroundedPixelSprite(image: bImg, height: h, isHovered: isHov)
                                    BoilerLiveOverlay(
                                        cpuFraction: item.weight,
                                        memoryFraction: item.extra,
                                        isHot: isHot,
                                        width: w,
                                        height: h
                                    )
                                    .offset(y: isHov ? -4 : 0)
                                }
                            }
                            PixelSteamPuffs(intensity: item.weight, dark: dark)
                                .offset(y: -22)
                        }
                        .frame(width: 82, height: h + 24, alignment: .bottom)
                    }
                    .position(x: cx, y: floorY - (h + 24) / 2 + 2)

                    DioramaNameplate(
                        title: shortName(item.title, limit: 14),
                        detail: item.detail,
                        highlighted: isActive || isHov || isHot,
                        hint: isHov ? (isActive ? "Clear filter" : "Filter app") : nil
                    )
                    .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 108, in: W), y: min(H - 14, floorY + 17))
                }

                // Roly supervising on the right
                if let rolyImg = PixelArt.roly(busiest >= 0.85 ? .worried : .idle, dark: dark) {
                    let rolyH: CGFloat = (56 * s).rounded()
                    GroundedPixelSprite(image: rolyImg, height: rolyH, facingLeft: true, reaction: reaction)
                        .position(x: rolyX, y: floorY + 3 - rolyH / 2)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }
}

private func shortName(_ text: String, limit: Int) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count > limit else { return trimmed }
    return String(trimmed.prefix(limit - 1)) + "…"
}
