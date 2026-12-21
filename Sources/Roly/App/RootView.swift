// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

struct RootView: View {
    @SceneStorage("page") private var page = Page.status
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(LiveModel.self) private var live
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
    @AppStorage("welcomeShown") private var welcomeShown = false
    @State private var isWelcoming = false
    @State private var isAskingAccess = false
    @MainActor private static var hasAskedForAccess = false

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let surface = Surface.page(scheme)
        VStack(spacing: 0) {
            WorkshopTopNav(
                selection: $page,
                cleanSize: clean.totalSize,
                updatesCount: updates.pendingCount,
                newStartupCount: startup.newLabels.count
            )
            WaitingNotice()
            ZStack {
                switch page {
                case .status: StatusView(model: status, startup: startup, processes: processes, clean: clean, updates: updates) { page = $0 }
                case .clean: CleanView(model: clean)
                case .apps: AppsView(model: apps)
                case .disk: DiskView(model: disk)
                case .history: HistoryView()
                case .processes: ProcessesView(model: processes, startup: startup.items)
                case .startup: StartupView(model: startup)
                case .updates: UpdatesView(model: updates)
                case .maintenance: MaintenanceView(model: maintenance)
                case .tools: ToolsView()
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
        .onChange(of: PageRequest.shared.page, initial: true) {
            guard let requested = PageRequest.shared.page else { return }
            page = requested
            PageRequest.shared.page = nil
        }
    }
}

/// Warm Tactile Studio Paper folder-tab rail: soft-shouldered tabs with per-page accent bars,
/// crisp pixel icons, and a rounded live telemetry pill on the trailing edge.
private struct WorkshopTopNav: View {
    @Binding var selection: Page
    let cleanSize: Int64
    let updatesCount: Int
    let newStartupCount: Int
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appearsActive) private var appearsActive

    private static let primaryPages: [Page] = Array(Page.allCases.prefix(6))
    private static let secondaryPages: [Page] = Array(Page.allCases.dropFirst(6))

    var body: some View {
        let railBg = Surface.tabRail(scheme)
        let pageBg = Surface.page(scheme)
        let rule = Surface.edge(scheme)
        let ink = Surface.ink(scheme)

        GeometryReader { geo in
            let showAll = geo.size.width >= 1020
            let showInactiveIcons = geo.size.width >= 1140
            let showStamp = geo.size.width >= 880

            ZStack(alignment: .leading) {
                WindowDragHandle()

                HStack(spacing: 0) {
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
                        .padding(.trailing, 11)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(FocusablePlainButtonStyle())
                    .overlay(alignment: .trailing) {
                        Rectangle().fill(rule).frame(width: 1).padding(.vertical, 9)
                    }

                    // 2. Folder-tab strip (ordered strictly by Page.allCases to match ⌘1–⌘0 & ⌃Tab)
                    HStack(spacing: 2) {
                        let tabs = showAll ? Page.allCases : Self.primaryPages
                        ForEach(tabs) { tab in
                            FolderTab(
                                page: tab,
                                label: Self.shortTitle(tab),
                                isSelected: selection == tab,
                                showIcon: selection == tab || showInactiveIcons,
                                badgeText: badgeText(for: tab),
                                badgeIsAlert: tab == .updates || tab == .startup,
                                pageBg: pageBg,
                                rule: rule
                            ) {
                                selection = tab
                            }
                        }
                        if !showAll {
                            moreMenu(pageBg: pageBg, rule: rule)
                        }
                        WindowDragHandle()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.leading, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // 3. Compact rounded telemetry pill (isolated LiveModel leaf for live RAM & free storage)
                    if showStamp {
                        LiveCornerStamp { selection = .processes }
                            .padding(.trailing, 10)
                    }
                }
                .opacity(appearsActive ? 1.0 : 0.72)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                ZStack(alignment: .bottom) {
                    railBg
                    Rectangle().fill(rule).frame(height: 1)
                }
            }
        }
        .frame(height: 42)
    }

    private func moreMenu(pageBg: Color, rule: Color) -> some View {
        let isSecondaryActive = Self.secondaryPages.contains(selection)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let activeTabShape = UnevenRoundedRectangle(
            topLeadingRadius: Radius.tab,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: Radius.tab,
            style: .continuous
        )
        let accent = selection.accent(scheme)

        return Menu {
            ForEach(Self.secondaryPages) { tab in
                Button {
                    selection = tab
                } label: {
                    Label(tab.title, systemImage: tab.symbol)
                }
            }
        } label: {
            HStack(spacing: 5) {
                if isSecondaryActive {
                    PixelBadgeView(icon: selection.artObject)
                        .frame(width: 14, height: 14)
                }
                Text(isSecondaryActive ? Self.shortTitle(selection) : String(localized: "More"))
                    .font(.system(size: 11.5, weight: isSecondaryActive ? .bold : .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
            }
            .foregroundStyle(isSecondaryActive ? ink : muted)
            .padding(.horizontal, 11)
            .padding(.top, isSecondaryActive ? 2 : 0)
            .frame(maxHeight: .infinity)
            .background {
                if isSecondaryActive {
                    activeTabShape
                        .fill(pageBg)
                        .padding(.top, 5)
                        .padding(.bottom, -1.5)
                        .overlay {
                            activeTabShape
                                .strokeBorder(rule.opacity(0.95), lineWidth: 1)
                                .padding(.top, 5)
                                .padding(.bottom, -2)
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(pageBg)
                                .frame(height: 3)
                                .padding(.horizontal, 1)
                                .offset(y: 1.5)
                        }
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(accent)
                                .frame(height: 2.5)
                                .clipShape(activeTabShape)
                                .padding(.top, 5)
                                .padding(.horizontal, 1)
                        }
                }
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(FocusablePlainButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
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

    private func badgeText(for page: Page) -> String? {
        switch page {
        case .clean: cleanSize > 0 ? bytes(cleanSize) : nil
        case .updates: updatesCount > 0 ? "\(updatesCount)" : nil
        case .startup: newStartupCount > 0 ? "\(newStartupCount)" : nil
        default: nil
        }
    }
}

private struct BrandRolyBadge: View {
    @Environment(LiveModel.self) private var live

    var body: some View {
        PixelBadgeView(roly: live.advice().first != nil ? .worried : .idle)
            .frame(width: 22, height: 17)
    }
}

private struct LiveCornerStamp: View {
    let action: () -> Void
    @State private var isHovered = false
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let alert = isUnderStrain
        let pillShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(alert ? warnFg : Surface.ok(scheme))
                    .frame(width: 6, height: 6)
                Text(verbatim: stampText)
                    .font(.system(size: 10.5, weight: alert ? .bold : .semibold, design: .monospaced))
                    .monospacedDigit()
                    .tracking(0.2)
                    .foregroundStyle(alert ? warnFg : (isHovered ? ink : muted))
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background {
                pillShape.fill(alert ? warn : (isHovered ? ink.opacity(0.08) : Surface.card(scheme).opacity(0.85)))
            }
            .overlay {
                pillShape.strokeBorder(alert ? warn : Surface.edge(scheme), lineWidth: 1)
            }
            .contentShape(pillShape)
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .help("Open Processes")
    }

    /// Matches `HealthAdvice` memory pressure so the top rail never contradicts `OverviewHero`.
    private var isUnderStrain: Bool {
        if live.memoryPressure != .normal { return true }
        if let cpu = live.metrics?.cpuPercent, cpu >= 85 { return true }
        return false
    }

    private var stampText: String {
        var parts: [String] = []
        if let mem = live.metrics?.memory {
            parts.append("RAM \(Int(mem.percent.rounded()))%")
        } else if let cpu = live.metrics?.cpuPercent {
            parts.append("CPU \(Int(cpu.rounded()))%")
        }
        if let disk = live.metrics?.disk {
            let free = shortBytes(Double(disk.free))
            parts.append("\(free.number) \(free.unit.uppercased()) FREE")
        }
        return parts.isEmpty ? "LIVE" : parts.joined(separator: " · ")
    }
}

private struct FolderTab: View {
    let page: Page
    let label: String
    let isSelected: Bool
    let showIcon: Bool
    let badgeText: String?
    let badgeIsAlert: Bool
    let pageBg: Color
    let rule: Color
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
                    Group {
                        if page == .status {
                            PixelBadgeView(roly: .idle)
                        } else {
                            PixelBadgeView(icon: page.artObject)
                        }
                    }
                    .frame(width: 14, height: 14)
                    .opacity(isSelected ? 1.0 : (isHovered ? 0.92 : 0.72))
                    .accessibilityHidden(true)
                }
                Text(label)
                    .font(.system(size: 11.5, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? ink : (isHovered ? ink : muted))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(badgeIsAlert ? warnFg : muted)
                        .lineLimit(1)
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1.5)
                        .background(badgeIsAlert ? warn : ink.opacity(0.08), in: badgeShape)
                        .fixedSize()
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, isSelected ? 11 : 8.5)
            .padding(.top, isSelected ? 2 : 0)
            .frame(maxHeight: .infinity)
            .background {
                if isSelected {
                    // Tactile rounded folder tab that overlaps the rail bottom rule into the page paper.
                    activeShape
                        .fill(pageBg)
                        .padding(.top, 5)
                        .padding(.bottom, -1.5)
                        .overlay {
                            activeShape
                                .strokeBorder(rule.opacity(0.95), lineWidth: 1)
                                .padding(.top, 5)
                                .padding(.bottom, -2)
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(pageBg)
                                .frame(height: 3)
                                .padding(.horizontal, 1)
                                .offset(y: 1.5)
                        }
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(accent)
                                .frame(height: 2.5)
                                .clipShape(activeShape)
                                .padding(.top, 5)
                                .padding(.horizontal, 1)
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
