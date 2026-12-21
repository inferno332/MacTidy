// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

// MARK: - Full-Width Office Wall Backdrop (Zero Torn Edge for reserve == 0 Strips)

/// Uses `room-workshop` (clean plaster/brick + hanging lamp + wood floor with zero torn edge)
/// for full-width compact strips (`ToolsBenchScene`, `MenuBarCompanionHeader`).
struct OfficeInteriorStripBackdrop: View {
    var body: some View {
        DioramaBackdropView(room: .workshop)
    }
}

// MARK: - 1. Updates: Postal Parcel Dock Scene

public struct UpdatesDockScene: View {
    let items: [SceneItem]
    let isChecking: Bool
    let isUpdating: Bool
    let hasChecked: Bool
    let reserve: CGFloat
    let paperOverride: Color?
    let tap: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        items: [SceneItem],
        isChecking: Bool,
        isUpdating: Bool,
        hasChecked: Bool,
        reserve: CGFloat = 0,
        paperOverride: Color? = nil,
        tap: ((String) -> Void)? = nil
    ) {
        self.items = items
        self.isChecking = isChecking
        self.isUpdating = isUpdating
        self.hasChecked = hasChecked
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.tap = tap
    }

    public var body: some View {
        let dark = scheme == .dark
        let shown = Array(items.prefix(5))

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let g = DioramaLayout.stationGeometry(width: W, height: H)
            let hasTags = !quietStage && !shown.isEmpty
            let floorY = H * (hasTags ? 0.77 : (quietStage ? 0.85 : 0.84))
            let s = min(1.0, max(0.60, H / 160.0))
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let halX = max(stageLeft + 150, max(g.platformStepX + 30 * s, W - 78 * s)).rounded()
            let parcelsRight = max(stageLeft + 100, min(g.platformStepX - 24 * s, halX - 54 * s))
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 52 * s, maxX: parcelsRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .station, reserve: reserve, paperOverride: paperOverride)

                if liveStage {
                    DioramaSKHost(
                        state: UpdatesDockSKScene.State(
                            items: shown,
                            isChecking: isChecking,
                            isUpdating: isUpdating,
                            hasChecked: hasChecked,
                            reserve: reserve,
                            dark: dark,
                            quiet: quietStage
                        ),
                        makeScene: { UpdatesDockSKScene() },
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
                    staticSnapshot(dark: dark, floorY: floorY, platformY: g.platformY, s: s, stageLeft: stageLeft, halX: halX, parcelsRight: parcelsRight, shown: shown, centers: centers)
                }

                if quietStage {
                    if let hoveredID, let pair = zip(shown, centers).first(where: { $0.0.id == hoveredID }) {
                        DioramaNameplate(
                            title: shortLabel(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: true
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, floorY - 58))
                    }
                } else {
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
                        DioramaNameplate(
                            title: shortLabel(pair.0.title, limit: 13),
                            detail: pair.0.detail,
                            highlighted: pair.0.selected > 0 || hoveredID == pair.0.id
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 88, in: W), y: min(H - 18.5, floorY + 15))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, floorY: CGFloat, platformY: CGFloat, s: CGFloat, stageLeft: CGFloat, halX: CGFloat, parcelsRight: CGFloat, shown: [SceneItem], centers: [CGFloat]) -> some View {
        let rolyPose: RolyPose = isChecking ? .working : (!shown.isEmpty ? .discovering : hasChecked ? .celebrating : .idle)
        if let halImg = PixelArt.cast(!shown.isEmpty ? .halWaving : .halIdle, dark: dark) {
            let h: CGFloat = 62 * s
            GroundedPixelSprite(image: halImg, height: h)
                .position(x: halX, y: platformY - h / 2)
        }
        ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { idx, pair in
            let kind: DioramaProp = idx % 3 == 0 ? .parcelTaped : idx % 3 == 1 ? .suitcaseCobalt : .suitcaseCoral
            if let img = PixelArt.prop(kind, dark: dark) {
                let h: CGFloat = 42 * s
                GroundedPixelSprite(image: img, height: h)
                    .position(x: pair.1, y: floorY - h / 2)
            }
        }
        if let rolyImg = PixelArt.roly(rolyPose, dark: dark) {
            let h: CGFloat = 50 * s
            let rx = shown.isEmpty ? stageLeft + (parcelsRight - stageLeft) * 0.42 : stageLeft + 24 * s
            GroundedPixelSprite(image: rolyImg, height: h, facingLeft: true)
                .position(x: rx, y: floorY - h / 2)
        }
    }
}

// MARK: - 2. Startup Items: Clockwork Switchboard Scene

public struct StartupClockworkScene: View {
    let totalCount: Int
    let enabledCount: Int
    let newCount: Int
    let brokenCount: Int
    let activeFilter: String
    let tapFilter: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        totalCount: Int,
        enabledCount: Int,
        newCount: Int,
        brokenCount: Int,
        activeFilter: String,
        tapFilter: ((String) -> Void)? = nil
    ) {
        self.totalCount = totalCount
        self.enabledCount = enabledCount
        self.newCount = newCount
        self.brokenCount = brokenCount
        self.activeFilter = activeFilter
        self.tapFilter = tapFilter
    }

    public var body: some View {
        let dark = scheme == .dark
        let banks: [(id: String, title: String, detail: String)] = [
            ("all", "All", "\(totalCount)"),
            ("on", "On", "\(enabledCount)"),
            ("new", "New", "\(newCount)"),
            ("broken", "Broken", "\(brokenCount)"),
        ]

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let floorY = H * (quietStage ? 0.84 : 0.775)
            let s = min(1.0, max(0.62, H / 118.0))
            let bankLeft: CGFloat = 148
            let bankRight = max(bankLeft + 180, W - 144)
            let centers = DioramaLayout.slots(count: banks.count, minX: bankLeft, maxX: bankRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .control)

                if liveStage {
                    DioramaSKHost(
                        state: StartupClockworkSKScene.State(
                            totalCount: totalCount,
                            enabledCount: enabledCount,
                            newCount: newCount,
                            brokenCount: brokenCount,
                            activeFilter: activeFilter,
                            dark: dark,
                            quiet: quietStage
                        ),
                        makeScene: { StartupClockworkSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTapFilter = tapFilter
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, W: W, floorY: floorY, s: s)
                }

                if quietStage {
                    if let hoveredID, let pair = zip(banks, centers).first(where: { $0.0.id == hoveredID }) {
                        DioramaNameplate(
                            title: pair.0.title,
                            detail: pair.0.detail,
                            highlighted: true
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 88, in: W, margin: 12), y: max(22, floorY - 58))
                    }
                } else {
                    ForEach(Array(zip(banks, centers).enumerated()), id: \.element.0.id) { _, pair in
                        let bank = pair.0
                        let isActive = activeFilter == bank.id || hoveredID == bank.id
                        DioramaNameplate(
                            title: bank.title,
                            detail: bank.detail,
                            highlighted: isActive || (bank.id == "broken" && brokenCount > 0)
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 70, in: W), y: min(H - 18.5, floorY + 15))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, W: CGFloat, floorY: CGFloat, s: CGFloat) -> some View {
        let alarmed = brokenCount > 0
        if let voltImg = PixelArt.cast(alarmed ? .voltAlarmed : .voltCalm, dark: dark) {
            GroundedPixelSprite(image: voltImg, height: 52 * s)
                .position(x: 48, y: floorY - 26 * s)
        }
        if let rolyImg = PixelArt.roly(alarmed ? .worried : .idle, dark: dark) {
            GroundedPixelSprite(image: rolyImg, height: 50 * s)
                .position(x: W - 50, y: floorY - 25 * s)
        }
    }
}

// MARK: - 3. Maintenance: Workshop Tune-Up Bench Scene

public struct MaintenanceBenchScene: View {
    let runningTaskTitle: String?
    let completedCount: Int
    let findsCount: Int
    let onTapStation: ((Int) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        runningTaskTitle: String? = nil,
        completedCount: Int = 0,
        findsCount: Int = 0,
        onTapStation: ((Int) -> Void)? = nil
    ) {
        self.runningTaskTitle = runningTaskTitle
        self.completedCount = completedCount
        self.findsCount = findsCount
        self.onTapStation = onTapStation
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let floorY = H * 0.84
            let s = min(1.0, max(0.62, H / 118.0))

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .workshop)

                if liveStage {
                    DioramaSKHost(
                        state: MaintenanceBenchSKScene.State(
                            runningTaskTitle: runningTaskTitle,
                            completedCount: completedCount,
                            findsCount: findsCount,
                            dark: dark
                        ),
                        makeScene: { MaintenanceBenchSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTapStation = onTapStation
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, W: W, floorY: floorY, s: s)
                }

                if let hoveredID {
                    let (title, detail, cx) = hoverInfo(for: hoveredID, width: W)
                    DioramaNameplate(title: title, detail: detail, highlighted: true)
                        .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 112, in: W, margin: 12), y: max(20, floorY - 72 * s))
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    private func hoverInfo(for id: String, width W: CGFloat) -> (String, String, CGFloat) {
        switch id {
        case "st-0":
            return (String(localized: "Quick repairs"), runningTaskTitle ?? String(localized: "Maintenance"), W * 0.26)
        case "st-1":
            return (String(localized: "Finder defaults"), String(localized: "Maintenance"), W * 0.50)
        default:
            return (String(localized: "Maintenance"), "\(completedCount)", W * 0.74)
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, W: CGFloat, floorY: CGFloat, s: CGFloat) -> some View {
        if let voltImg = PixelArt.cast(runningTaskTitle != nil ? .voltAlarmed : .voltCalm, dark: dark) {
            GroundedPixelSprite(image: voltImg, height: 52 * s)
                .position(x: W * 0.10, y: floorY - 26 * s)
        }
        if let macImg = PixelArt.prop(.macMachine, dark: dark) {
            GroundedPixelSprite(image: macImg, height: 56 * s)
                .position(x: W * 0.74, y: floorY - 28 * s)
        }
        if let rolyImg = PixelArt.roly(runningTaskTitle != nil ? .working : .idle, dark: dark) {
            GroundedPixelSprite(image: rolyImg, height: 50 * s)
                .position(x: W * 0.90, y: floorY - 25 * s)
        }
    }
}

// MARK: - 4. Tools: Living Gadget Workbench Scene

public struct ToolsBenchScene: View {
    let isAwakeOn: Bool
    let driveCount: Int
    let isTestingSpeed: Bool
    let isOnline: Bool
    let onToggleAwake: (() -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        isAwakeOn: Bool,
        driveCount: Int,
        isTestingSpeed: Bool,
        isOnline: Bool,
        onToggleAwake: (() -> Void)? = nil
    ) {
        self.isAwakeOn = isAwakeOn
        self.driveCount = driveCount
        self.isTestingSpeed = isTestingSpeed
        self.isOnline = isOnline
        self.onToggleAwake = onToggleAwake
    }

    public var body: some View {
        let dark = scheme == .dark

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let floorY = H * 0.84
            let s = min(1.0, max(0.62, H / 120.0))
            let slots = DioramaLayout.slots(count: 4, minX: W * 0.14, maxX: W * 0.74)

            ZStack(alignment: .topLeading) {
                OfficeInteriorStripBackdrop()

                if liveStage {
                    DioramaSKHost(
                        state: ToolsBenchSKScene.State(
                            isAwakeOn: isAwakeOn,
                            driveCount: driveCount,
                            isTestingSpeed: isTestingSpeed,
                            isOnline: isOnline,
                            dark: dark,
                            quiet: quietStage
                        ),
                        makeScene: { ToolsBenchSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onToggleAwake = onToggleAwake
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, W: W, floorY: floorY, s: s)
                }

                if let hoveredID, slots.count == 4 {
                    let (title, detail, cx) = hoverInfo(for: hoveredID, slots: slots)
                    DioramaNameplate(title: title, detail: detail, highlighted: true)
                        .position(x: DioramaLayout.clampedTagX(cx, tagWidth: 112, in: W, margin: 12), y: max(20, floorY - 72 * s))
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    private func hoverInfo(for id: String, slots: [CGFloat]) -> (String, String, CGFloat) {
        switch id {
        case "mug":
            return (String(localized: "Keep Mac Awake"), isAwakeOn ? String(localized: "On") : String(localized: "Off"), slots[0])
        case "drives":
            return (String(localized: "External Drives"), "\(driveCount)", slots[1])
        case "mast":
            return (String(localized: "Network"), isOnline ? String(localized: "On") : String(localized: "Offline"), slots[2])
        default:
            return (String(localized: "Tools"), String(localized: "Quick utilities"), slots[3])
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, W: CGFloat, floorY: CGFloat, s: CGFloat) -> some View {
        if let crateImg = PixelArt.prop(.warehouseCrate, dark: dark) {
            GroundedPixelSprite(image: crateImg, height: 32 * s)
                .position(x: W * 0.34, y: floorY - 16 * s)
        }
        if let rolyImg = PixelArt.roly(isAwakeOn ? .discovering : .idle, dark: dark) {
            GroundedPixelSprite(image: rolyImg, height: 50 * s)
                .position(x: W * 0.88, y: floorY - 25 * s)
        }
    }
}

// MARK: - 5. History: Trash Archive Ledger Scene

public struct HistoryArchiveScene: View {
    let batches: [SceneItem]
    let isRestoring: Bool
    let reserve: CGFloat
    let paperOverride: Color?
    let tapBatch: ((String) -> Void)?

    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dioramaLiveStage) private var liveStage
    @Environment(\.dioramaQuietStage) private var quietStage

    public init(
        batches: [SceneItem],
        isRestoring: Bool,
        reserve: CGFloat = 0,
        paperOverride: Color? = nil,
        tapBatch: ((String) -> Void)? = nil
    ) {
        self.batches = batches
        self.isRestoring = isRestoring
        self.reserve = reserve
        self.paperOverride = paperOverride
        self.tapBatch = tapBatch
    }

    public var body: some View {
        let dark = scheme == .dark
        let shown = Array(batches.prefix(4))

        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let hasTags = !quietStage && !shown.isEmpty
            let floorY = H * (hasTags ? 0.75 : 0.85)
            let s = min(1.0, max(0.60, H / 145.0))
            let stageLeft = reserve > 0 ? reserve + 26 : 24
            let rolyX = (W - 48 * s).rounded()
            let itemsRight = max(stageLeft + 100, rolyX - 60 * s)
            let centers = DioramaLayout.slots(count: shown.count, minX: stageLeft + 58 * s, maxX: itemsRight)

            ZStack(alignment: .topLeading) {
                DioramaBackdropView(room: .warehouse, reserve: reserve, paperOverride: paperOverride)

                if liveStage {
                    DioramaSKHost(
                        state: HistoryArchiveSKScene.State(
                            batches: shown,
                            isRestoring: isRestoring,
                            reserve: reserve,
                            dark: dark,
                            quiet: quietStage
                        ),
                        makeScene: { HistoryArchiveSKScene() },
                        configureCallbacks: { scene in
                            scene.onHoverChange = { hoveredID = $0 }
                            scene.onTapBatch = tapBatch
                        },
                        applyState: { scene, state, size in
                            scene.apply(state, size: size)
                        }
                    )
                    .frame(width: W, height: H)
                } else {
                    staticSnapshot(dark: dark, floorY: floorY, s: s, stageLeft: stageLeft, rolyX: rolyX, shown: shown, centers: centers)
                }

                if quietStage {
                    if let hoveredID, let pair = zip(shown, centers).first(where: { $0.0.id == hoveredID }) {
                        DioramaNameplate(
                            title: shortLabel(pair.0.title, limit: 16),
                            detail: pair.0.detail,
                            highlighted: true
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 112, in: W, margin: 12), y: max(22, floorY - 58))
                    }
                } else {
                    ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
                        DioramaNameplate(
                            title: shortLabel(pair.0.title, limit: 14),
                            detail: pair.0.detail,
                            highlighted: hoveredID == pair.0.id
                        )
                        .position(x: DioramaLayout.clampedTagX(pair.1, tagWidth: 92, in: W), y: min(H - 18.5, floorY + 15))
                    }
                }
            }
            .frame(width: W, height: H, alignment: .topLeading)
            .clipped()
        }
    }

    @ViewBuilder
    private func staticSnapshot(dark: Bool, floorY: CGFloat, s: CGFloat, stageLeft: CGFloat, rolyX: CGFloat, shown: [SceneItem], centers: [CGFloat]) -> some View {
        ForEach(Array(zip(shown, centers).enumerated()), id: \.element.0.id) { _, pair in
            if let img = PixelArt.prop(.warehouseCrate, dark: dark) {
                let h: CGFloat = 42 * s
                GroundedPixelSprite(image: img, height: h)
                    .position(x: pair.1, y: floorY - h / 2)
            }
        }
        if let ottImg = PixelArt.cast(.ottilieIdle, dark: dark) {
            GroundedPixelSprite(image: ottImg, height: 44 * s)
                .position(x: stageLeft + 30 * s, y: floorY - 22 * s)
        }
        if let rolyImg = PixelArt.roly(shown.isEmpty ? .resting : .idle, dark: dark) {
            GroundedPixelSprite(image: rolyImg, height: 50 * s)
                .position(x: rolyX, y: floorY - 25 * s)
        }
    }
}

// MARK: - 6. Menu Bar Living Companion Vignette

/// Compact zero-overhead workshop backdrop with 2-frame breathing Roly for the menu bar HUD.
/// Uses `RolyView` (low-frequency periodic frame swap, zero SKView overhead when closed).
public struct MenuBarCompanionHeader<Content: View>: View {
    let pose: RolyPose
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme
    @State private var hopCount = 0

    public init(pose: RolyPose, @ViewBuilder content: () -> Content) {
        self.pose = pose
        self.content = content()
    }

    public var body: some View {
        let dark = scheme == .dark
        ZStack(alignment: .leading) {
            OfficeInteriorStripBackdrop()
                .opacity(dark ? 0.34 : 0.24)
            LinearGradient(
                colors: [
                    DioramaPalette.paper(dark).opacity(0.95),
                    DioramaPalette.paper(dark).opacity(0.76),
                    DioramaPalette.paper(dark).opacity(0.62),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            HStack(spacing: 10) {
                Button {
                    hopCount += 1
                } label: {
                    RolyView(pose, animates: true)
                        .frame(width: 56, height: 42)
                        .keyframeAnimator(initialValue: CGFloat(0), trigger: hopCount) { view, hop in
                            view.offset(y: -hop)
                        } keyframes: { _ in
                            KeyframeTrack {
                                CubicKeyframe(5, duration: 0.10)
                                SpringKeyframe(0, duration: 0.22, spring: .snappy)
                            }
                        }
                }
                .buttonStyle(.plain)
                .help("Roly")
                content
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}

private func shortLabel(_ text: String, limit: Int) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count > limit else { return trimmed }
    return String(trimmed.prefix(limit - 1)) + "…"
}
