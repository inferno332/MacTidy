// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyArt
import TidyCore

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
        ZStack {
            Group {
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
            // A new page is laid on the table: it rises into place while the old one fades.
            .id(page)
            .transition(.pageArrival)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .motion(Motion.page, value: page)
        .environment(\.paper, surface)
        .environment(\.pageTint, page.tileColor)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                WorkshopTopNav(
                    selection: $page,
                    cleanSize: clean.totalSize,
                    updatesCount: updates.pendingCount,
                    newStartupCount: startup.newLabels.count
                )
                WaitingNotice()
            }
        }
        .navigationTitle(page.title)
        // Lists sit on the page itself, so a page is one even archival surface.
        .scrollContentBackground(.hidden)
        // Unified Field-Notes dot-grid stationery across every page.
        .background { DotGridBackdrop() }
        .toolbarBackground(Surface.tabRail(scheme), for: .windowToolbar)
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

/// Flat Editorial Ledger folder-tab rail (Direction 1, inspired by raw print & Beboldr):
/// edge-to-edge 0 pt tabs separated by 1 pt ink rules. The active tab drops its bottom rule and
/// flows directly into the page paper. A solid inverted corner stamp shows live RAM & free disk.
private struct WorkshopTopNav: View {
    @Binding var selection: Page
    let cleanSize: Int64
    let updatesCount: Int
    let newStartupCount: Int
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    private static let primaryPages: [Page] = [.status, .clean, .apps, .disk, .processes, .updates]
    private static let secondaryPages: [Page] = [.startup, .maintenance, .tools, .history]
    private static let allOrdered: [Page] = [.status, .clean, .apps, .disk, .processes, .updates, .startup, .maintenance, .tools, .history]

    var body: some View {
        let railBg = Surface.tabRail(scheme)
        let pageBg = Surface.page(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let ink = Surface.ink(scheme)
        let alert = isUnderStrain

        GeometryReader { geo in
            let showAll = geo.size.width >= 990
            let showStamp = geo.size.width >= 880

            HStack(spacing: 0) {
                // 1. Brand block
                Button { selection = .status } label: {
                    HStack(spacing: 7) {
                        PixelBadgeView(roly: live.advice().first != nil ? .worried : .idle)
                            .frame(width: 24, height: 18)
                        Text(verbatim: "MacTidy")
                            .font(.system(size: 13, weight: .heavy))
                            .tracking(-0.2)
                            .foregroundStyle(ink)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .trailing) { Rectangle().fill(rule).frame(width: 1) }

                // 2. Folder-tab strip
                HStack(spacing: 0) {
                    let tabs = showAll ? Self.allOrdered : Self.primaryPages
                    ForEach(tabs) { tab in
                        FolderTab(
                            label: Self.shortTitle(tab),
                            isSelected: selection == tab,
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
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // 3. Inverted ink corner stamp (live RAM & free storage)
                if showStamp {
                    Button { selection = .processes } label: {
                        Text(stampText)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .tracking(0.3)
                            .foregroundStyle(alert ? Surface.warnText(scheme) : pageBg)
                            .padding(.horizontal, 15)
                            .frame(maxHeight: .infinity)
                            .background(alert ? Surface.warn(scheme) : ink)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Open Processes")
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                ZStack(alignment: .bottom) {
                    railBg
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }
            }
        }
        .frame(height: 40)
        .clipped()
    }

    private func moreMenu(pageBg: Color, rule: Color) -> some View {
        let isSecondaryActive = Self.secondaryPages.contains(selection)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return Menu {
            ForEach(Self.secondaryPages) { tab in
                Button {
                    selection = tab
                } label: {
                    Label(tab.title, systemImage: tab.symbol)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(isSecondaryActive ? Self.shortTitle(selection) : String(localized: "More"))
                    .font(.system(size: 12, weight: isSecondaryActive ? .bold : .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
            }
            .foregroundStyle(isSecondaryActive ? ink : muted)
            .padding(.horizontal, 13)
            .frame(maxHeight: .infinity)
            .background {
                if isSecondaryActive { pageBg }
            }
            .overlay(alignment: .trailing) { Rectangle().fill(rule).frame(width: 1) }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(ink)
        .fixedSize()
    }

    private var isUnderStrain: Bool {
        if let mem = live.metrics?.memory, mem.percent >= 80 { return true }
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
            parts.append("\(bytes(disk.free).uppercased()) FREE")
        }
        return parts.isEmpty ? "LIVE" : parts.joined(separator: " · ")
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

private struct FolderTab: View {
    let label: String
    let isSelected: Bool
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

        Button(action: action) {
            HStack(spacing: 5.5) {
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? ink : (isHovered ? ink : muted))
                    .lineLimit(1)
                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(badgeIsAlert ? warnFg : muted)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(badgeIsAlert ? warn : ink.opacity(0.08))
                }
            }
            .padding(.horizontal, 12)
            .frame(maxHeight: .infinity)
            .background {
                if isSelected {
                    // Drops down over the bottom rail rule so the active tab opens into the page.
                    pageBg.padding(.bottom, -1.5)
                } else if isHovered {
                    ink.opacity(0.04)
                }
            }
            .overlay(alignment: .trailing) {
                Rectangle().fill(rule).frame(width: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
