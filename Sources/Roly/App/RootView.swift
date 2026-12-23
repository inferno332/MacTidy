// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

struct RootView: View {
    @SceneStorage("page") private var page = Page.status
    @SceneStorage("lastAppsPage") private var lastAppsPage = Page.apps
    @SceneStorage("lastSystemPage") private var lastSystemPage = Page.maintenance
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(LiveModel.self) private var live
    @Environment(ToolsModel.self) private var tools
    @Environment(HistoryStore.self) private var history
    @Environment(RemovedAppsModel.self) private var removedApps
    // Models live here so a scan survives switching pages.
    @State private var status = StatusModel()
    @State private var clean = CleanModel()
    @State private var apps = AppsModel()
    @State private var processes = ProcessesModel()
    @State private var startup = StartupModel()
    @State private var updates = UpdatesModel()
    @State private var disk = DiskModel()
    @State private var maintenance = MaintenanceModel()
    @State private var access = AccessModel()
    /// When the window opened, or when History was last looked at. Not a count: that goes down when entries are cleared.
    @State private var historySeen = Date.now
    @AppStorage("welcomeShown") private var welcomeShown = false
    @State private var isWelcoming = false
    @State private var isAskingAccess = false
    @MainActor private static var hasAskedForAccess = false

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let surface = Surface.page(scheme)
        let hasUnseenHistory = page != .history && history.batches.contains { $0.date > historySeen }
        VStack(spacing: 0) {
            WorkshopTopNav(
                selection: $page,
                lastAppsPage: lastAppsPage,
                lastSystemPage: lastSystemPage,
                cleanSize: clean.readySize,
                updatesCount: updates.pendingCount,
                newStartupCount: startup.newLabels.count,
                isCleanBusy: clean.isScanning || clean.isMoving,
                isAppsBusy: updates.isChecking || updates.isBusy || apps.isMoving,
                isDiskBusy: disk.isScanning || disk.isMoving,
                isSystemBusy: maintenance.outcomes.values.contains(.running) || tools.isTestingSpeed,
                hasUnseenHistory: hasUnseenHistory
            )
            WaitingNotice()
            ZStack {
                switch page {
                case .status: StatusView(model: status, startup: startup, processes: processes, clean: clean, appsSize: apps.knownSize) { page = $0 }
                case .clean: CleanView(model: clean)
                case .apps: AppsView(model: apps, page: $page, updatesCount: updates.pendingCount)
                case .disk: DiskView(model: disk)
                case .history: HistoryView()
                case .processes: ProcessesView(model: processes, startup: startup.items)
                case .startup: StartupView(model: startup, page: $page)
                case .updates: UpdatesView(model: updates, page: $page)
                case .maintenance: MaintenanceView(model: maintenance, startup: startup, page: $page)
                case .tools: ToolsView(startup: startup, page: $page)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.paper, surface)
        .environment(\.pageTint, page.accent(scheme))
        // Lists sit on the page itself, so a page is one even archival surface.
        .scrollContentBackground(.hidden)
        // Unified Editorial Broadsheet matte paper surface across every page.
        .background { DotGridBackdrop() }
        .background { WindowChromeConfigurator() }
        .sheet(isPresented: $isWelcoming) { WelcomeView() }
        .sheet(isPresented: $isAskingAccess) { AccessRequestSheet() }
        .sheet(item: Bindable(removedApps).reviewing) { RemovedAppSheet(model: removedApps, removed: $0) }
        // Outside the sheet, so the sheet gets it too.
        .environment(access)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in access.refresh() }
        .focusedSceneValue(\.page, $page)
        .onAppear {
            PageRequest.shared.showWindow = { openWindow(id: "main") }
            PageRequest.shared.openSettings = { openSettings() }
            processes.onRead = live.track
            isWelcoming = !welcomeShown
            // The welcome sheet already covers it on the first launch.
            // Once per launch, not each time the window opens again.
            isAskingAccess = welcomeShown && access.shouldAsk && !Self.hasAskedForAccess
            Self.hasAskedForAccess = true
            welcomeShown = true
        }
        .onChange(of: page) { previous, next in
            if [.apps, .updates].contains(next) {
                lastAppsPage = next
            }
            if [.startup, .maintenance, .tools].contains(next) {
                lastSystemPage = next
            }
            // On the way out too, for what arrived while it was open.
            if [previous, next].contains(.history) { historySeen = .now }
        }
        .onChange(of: PageRequest.shared.page, initial: true) {
            guard let requested = PageRequest.shared.page else { return }
            page = requested
            PageRequest.shared.page = nil
        }
    }
}

/// Distilled horizontal top bar: 6 calm primary tabs (grouping Installed and Updates under Apps,
/// and Startup, Maintenance, and Tools under System), trailing History button, and borderless live telemetry stamp.
private struct WorkshopTopNav: View {
    @Binding var selection: Page
    let lastAppsPage: Page
    let lastSystemPage: Page
    let cleanSize: Int64
    let updatesCount: Int
    let newStartupCount: Int
    let isCleanBusy: Bool
    let isAppsBusy: Bool
    let isDiskBusy: Bool
    let isSystemBusy: Bool
    let hasUnseenHistory: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appearsActive) private var appearsActive

    private static let appsPages: Set<Page> = [.apps, .updates]
    private static let systemPages: Set<Page> = [.startup, .maintenance, .tools]

    var body: some View {
        let pageBg = Surface.page(scheme)
        let rule = Surface.hairline(scheme)

        GeometryReader { geo in
            let compactTabs = geo.size.width < 880

            ZStack(alignment: .leading) {
                WindowDragHandle()

                // The tabs must never push the logo under the window buttons, so what the pages also show gives way.
                ViewThatFits(in: .horizontal) {
                    bar(compactTabs: compactTabs, showSize: true, showStamp: true, pageBg: pageBg)
                    bar(compactTabs: compactTabs, showSize: false, showStamp: true, pageBg: pageBg)
                    bar(compactTabs: compactTabs, showSize: false, showStamp: false, pageBg: pageBg)
                }
                .opacity(appearsActive ? 1.0 : 0.72)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            .background {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(scheme == .dark ? 0.24 : 0.042)
                    Rectangle().fill(rule).frame(height: 1)
                }
            }
        }
        .frame(height: 42)
    }

    private func bar(compactTabs: Bool, showSize: Bool, showStamp: Bool, pageBg: Color) -> some View {
        let ink = Surface.ink(scheme)
        let isAppsActive = Self.appsPages.contains(selection)
        let activeAppsPage = isAppsActive ? selection : lastAppsPage
        let isSystemActive = Self.systemPages.contains(selection)
        let activeSystemPage = isSystemActive ? selection : lastSystemPage

        return HStack(spacing: 0) {
            // 0. Leading traffic-light zone (78 pt clears native macOS window controls cleanly)
            WindowDragHandle()
                .frame(width: 78)
                .frame(maxHeight: .infinity)

            // 1. Brand block (isolated LiveModel observer so the tab rail never rebuilds on 2s ticks)
            Button { selection = .status } label: {
                HStack(spacing: 6) {
                    BrandRolyBadge()
                    Text(verbatim: "Roly")
                        .font(.system(size: 12.5, weight: .heavy))
                        .tracking(-0.2)
                        .foregroundStyle(ink)
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.leading, 8)
                .padding(.trailing, 12)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(FocusablePlainButtonStyle())

            // 2. Distilled 6-tab strip (all 10 shortcuts ⌘1–⌘0 & ⌃Tab remain active)
            HStack(spacing: compactTabs ? 1 : 2) {
                FolderTab(
                    page: .status,
                    label: Self.shortTitle(.status),
                    isSelected: selection == .status,
                    showIcon: false,
                    compact: compactTabs,
                    badgeText: nil,
                    badgeIsAlert: false,
                    pageBg: pageBg
                ) {
                    selection = .status
                }

                FolderTab(
                    page: .clean,
                    label: Self.shortTitle(.clean),
                    isSelected: selection == .clean,
                    showIcon: false,
                    compact: compactTabs,
                    isBusy: isCleanBusy,
                    badgeText: showSize && cleanSize > 0 ? bytes(cleanSize) : nil,
                    badgeIsAlert: false,
                    pageBg: pageBg
                ) {
                    selection = .clean
                }

                FolderTab(
                    page: activeAppsPage,
                    label: String(localized: "Apps"),
                    isSelected: isAppsActive,
                    showIcon: false,
                    compact: compactTabs,
                    isBusy: isAppsBusy,
                    badgeText: updatesCount > 0 ? "\(updatesCount)" : nil,
                    badgeIsAlert: true,
                    badgeHelp: String(localized: "Open Updates"),
                    onBadgeTap: { selection = .updates },
                    pageBg: pageBg
                ) {
                    selection = activeAppsPage
                }

                FolderTab(
                    page: .disk,
                    label: Self.shortTitle(.disk),
                    isSelected: selection == .disk,
                    showIcon: false,
                    compact: compactTabs,
                    isBusy: isDiskBusy,
                    badgeText: nil,
                    badgeIsAlert: false,
                    pageBg: pageBg
                ) {
                    selection = .disk
                }

                FolderTab(
                    page: .processes,
                    label: Self.shortTitle(.processes),
                    isSelected: selection == .processes,
                    showIcon: false,
                    compact: compactTabs,
                    badgeText: nil,
                    badgeIsAlert: false,
                    pageBg: pageBg
                ) {
                    selection = .processes
                }

                FolderTab(
                    page: activeSystemPage,
                    label: String(localized: "System"),
                    isSelected: isSystemActive,
                    showIcon: false,
                    compact: compactTabs,
                    isBusy: isSystemBusy,
                    badgeText: newStartupCount > 0 ? "\(newStartupCount)" : nil,
                    badgeIsAlert: true,
                    badgeHelp: String(localized: "Open Startup Items"),
                    onBadgeTap: { selection = .startup },
                    pageBg: pageBg
                ) {
                    selection = activeSystemPage
                }

                WindowDragHandle()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 3. Trailing History icon button (expands gently when active)
            historyTabButton(pageBg: pageBg, compact: compactTabs)
                .padding(.trailing, showStamp ? 6 : 10)

            // 4. Quiet borderless live telemetry stamp
            if showStamp {
                LiveCornerStamp { selection = $0 }
                    .padding(.trailing, 12)
            }
        }
    }

    private func historyTabButton(pageBg: Color, compact: Bool) -> some View {
        let isSelected = selection == .history
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let accent = Page.history.accent(scheme)
        let activeShape = UnevenRoundedRectangle(
            topLeadingRadius: Radius.tab,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: Radius.tab,
            style: .continuous
        )
        let hoverShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        return Button {
            selection = .history
        } label: {
            HStack(spacing: 5) {
                if isSelected {
                    Image(systemName: Page.history.symbol)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(ink)
                        .accessibilityHidden(true)
                    Text(Page.history.title)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                } else {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: Page.history.symbol)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(muted)
                            .frame(width: 26, height: 26)
                            .background(Color.clear, in: hoverShape)
                        if hasUnseenHistory {
                            Circle()
                                .fill(accent)
                                .frame(width: 6, height: 6)
                                .offset(x: -2, y: 3)
                        }
                    }
                }
            }
            .padding(.horizontal, isSelected ? (compact ? 9 : 11) : 2)
            .padding(.top, isSelected ? 2 : 0)
            .frame(maxHeight: .infinity)
            .background {
                if isSelected {
                    CottonPaperFill()
                        .clipShape(activeShape)
                        .padding(.top, 5)
                        .padding(.bottom, -1.5)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(accent)
                                .frame(height: 2.5)
                                .clipShape(activeShape)
                                .padding(.top, 5)
                        }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .help(Page.history.title)
        .accessibilityLabel(Page.history.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static func shortTitle(_ page: Page) -> String {
        switch page {
        case .status: String(localized: "Overview")
        case .clean: String(localized: "Clean Up")
        case .apps: String(localized: "Apps")
        case .disk: String(localized: "Disk")
        case .history: String(localized: "History")
        case .processes: String(localized: "Processes")
        case .startup: String(localized: "Startup")
        case .updates: String(localized: "Updates")
        case .maintenance: String(localized: "Maintenance")
        case .tools: String(localized: "Tools")
        }
    }
}

private struct BrandRolyBadge: View {
    var body: some View {
        if let cg = CottonStudioArt.appIcon() {
            Image(decorative: cg, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        }
    }
}

/// Memory and free space at a glance. Each half opens the page that explains it.
private struct LiveCornerStamp: View {
    let open: (Page) -> Void
    @State private var hovered: Page?
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let alert = isUnderStrain
        let pillShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        HStack(spacing: 0) {
            half(.processes, text: loadText, color: alert ? warnFg : hovered == .processes ? ink : muted) {
                Circle()
                    .fill(alert ? warnFg : Surface.ok(scheme))
                    .frame(width: 6, height: 6)
            }
            if let freeText {
                half(.disk, text: freeText, color: alert ? warnFg : hovered == .disk ? ink : muted) {
                    Text(verbatim: "·").foregroundStyle(alert ? warnFg : muted)
                }
            }
        }
        .font(.system(size: 10.5, weight: alert ? .bold : .semibold, design: .monospaced))
        .monospacedDigit()
        .tracking(0.2)
        .fixedSize()
        .padding(.horizontal, 6)
        .frame(height: 26)
        .background { pillShape.fill(alert ? warn : Surface.card(scheme).opacity(0.65)) }
        .overlay { if alert { pillShape.strokeBorder(warn, lineWidth: 1) } }
    }

    private func half(_ page: Page, text: String, color: Color, @ViewBuilder mark: () -> some View) -> some View {
        Button { open(page) } label: {
            HStack(spacing: 6) {
                mark()
                Text(verbatim: text).foregroundStyle(color)
            }
            .padding(.horizontal, 4)
            .frame(height: 26)
            .contentShape(.rect)
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { inside in
            if inside { hovered = page } else if hovered == page { hovered = nil }
        }
        .help(page == .disk ? "Open Disk Usage" : "Open Processes")
    }

    /// Matches `HealthAdvice` memory pressure so the top rail never contradicts `OverviewHero`.
    private var isUnderStrain: Bool {
        if live.memoryPressure != .normal { return true }
        if let cpu = live.metrics?.cpuPercent, cpu >= 85 { return true }
        return false
    }

    private var loadText: String {
        if let mem = live.metrics?.memory { return "RAM \(Int(mem.percent.rounded()))%" }
        return live.metrics?.cpuPercent.map { "CPU \(Int($0.rounded()))%" } ?? String(localized: "LIVE")
    }

    private var freeText: String? {
        live.metrics?.disk.map {
            let free = shortBytes(Double($0.free))
            return String(localized: "\(free.number) \(free.unit) free").uppercased()
        }
    }
}

private struct FolderTab: View {
    let page: Page
    let label: String
    let isSelected: Bool
    let showIcon: Bool
    var compact: Bool = false
    var isBusy: Bool = false
    let badgeText: String?
    let badgeIsAlert: Bool
    var badgeHelp: String? = nil
    var onBadgeTap: (() -> Void)? = nil
    let pageBg: Color
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let accent = page.accent(scheme)
        let activeShape = UnevenRoundedRectangle(
            topLeadingRadius: Radius.tab,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: Radius.tab,
            style: .continuous
        )
        let hoverShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let badgeShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

        Button(action: action) {
            HStack(spacing: 5) {
                if showIcon {
                    Image(systemName: page.symbol)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isSelected ? ink : muted)
                        .accessibilityHidden(true)
                }
                SteadyLabel(text: label, size: 12, isSelected: isSelected)
                    .foregroundStyle(isSelected || isHovered ? ink : muted)
                    .fixedSize(horizontal: true, vertical: false)
                if let badgeText {
                    let badge = Text(badgeText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(badgeIsAlert ? warnFg : muted)
                        .lineLimit(1)
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1.5)
                        .background(badgeIsAlert ? warn : ink.opacity(0.08), in: badgeShape)
                        .fixedSize()
                    Group {
                        if let onBadgeTap {
                            Button(action: onBadgeTap) { badge }
                                .buttonStyle(.plain)
                                .help(badgeHelp ?? label)
                        } else {
                            badge
                        }
                    }
                    .opacity(isBusy ? 0 : 1)
                    .overlay { if isBusy { spinner } }
                }
            }
            // In the tab's own padding, so starting work does not move the tabs beside it.
            .overlay(alignment: .trailing) {
                if isBusy, badgeText == nil { spinner.offset(x: 11) }
            }
            .fixedSize(horizontal: true, vertical: false)
            // The same for every tab, so the others stay under the pointer when one is chosen.
            .padding(.horizontal, compact ? 9 : 11)
            .padding(.top, isSelected ? 2 : 0)
            .frame(maxHeight: .infinity)
            .background {
                if isSelected {
                    // Seamless rounded folder tab cut from the exact same cotton paper sheet as the page below.
                    CottonPaperFill()
                        .clipShape(activeShape)
                        .padding(.top, 5)
                        .padding(.bottom, -1.5)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(accent)
                                .frame(height: 2.5)
                                .clipShape(activeShape)
                                .padding(.top, 5)
                        }
                } else if isHovered {
                    hoverShape
                        .fill(ink.opacity(0.065))
                        .padding(.vertical, 5)
                        .padding(.horizontal, 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var spinner: some View {
        ProgressView()
            .controlSize(.mini)
            .scaleEffect(0.72)
            .frame(width: 11, height: 11)
            // The tab stays a button for VoiceOver.
            .accessibilityHidden(true)
    }
}

/// Configures the main `NSWindow` for a single unified full-bleed Editorial Broadsheet header
/// with zero stacked macOS toolbar strip.
private struct WindowChromeConfigurator: NSViewRepresentable {
    final class ChromeView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configure(window)
        }

        func configure(_ window: NSWindow?) {
            guard let window else { return }
            if !window.titlebarAppearsTransparent { window.titlebarAppearsTransparent = true }
            if window.titleVisibility != .hidden { window.titleVisibility = .hidden }
            if !window.styleMask.contains(.fullSizeContentView) { window.styleMask.insert(.fullSizeContentView) }
            if window.toolbar != nil { window.toolbar = nil }
            if window.isMovableByWindowBackground { window.isMovableByWindowBackground = false }
        }
    }

    func makeNSView(context: Context) -> ChromeView { ChromeView() }
    func updateNSView(_ view: ChromeView, context: Context) { view.configure(view.window) }
}

/// Allows dragging the window from non-interactive areas of the unified top rail,
/// and supports double-clicking to zoom just like a native macOS title bar.
private struct WindowDragHandle: NSViewRepresentable {
    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }

    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ view: DragView, context: Context) {}
}
