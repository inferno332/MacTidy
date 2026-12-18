// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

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
        // The whole window is the garden's paper, so the sidebar, toolbar and page read as one place.
        let paper = Zen.Palette(scheme)
        NavigationSplitView {
            List(selection: Binding($page)) {
                ForEach(Page.groups, id: \.pages) { group in
                    if let title = group.title {
                        Section(title) { rows(group.pages) }
                    } else {
                        rows(group.pages)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200)
            .scrollContentBackground(.hidden)
            .background(paper.sidebar)
        } detail: {
            ZStack {
                Group {
                    switch page {
                    case .status: StatusView(model: status, startup: startup, processes: processes) { page = $0 }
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
            .motion(Motion.page, value: page)
            .environment(\.paper, page.paper(scheme))
            .environment(\.pageTint, page.tileColor)
            .safeAreaInset(edge: .top, spacing: 0) { WaitingNotice() }
            .navigationTitle(page.title)
            // Lists sit on the page itself, so a page is one even surface.
            .scrollContentBackground(.hidden)
            // Each page is its own corner of the garden, in its own paper.
            .background(page.paper(scheme))
            .toolbarBackground(page.paper(scheme), for: .windowToolbar)
        }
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

    private func rows(_ pages: [Page]) -> some View {
        ForEach(pages) { page in
            SidebarRow(page: page)
                .badge(badge(page))
        }
    }

    /// What each page found, so it can be seen without opening it.
    private func badge(_ page: Page) -> Text? {
        func count(_ number: Int) -> Text? { number > 0 ? Text(number, format: .number) : nil }
        return switch page {
        case .clean: clean.totalSize > 0 ? Text(bytes(clean.totalSize)) : nil
        case .updates: count(updates.pendingCount)
        case .startup: count(startup.newLabels.count)
        default: nil
        }
    }
}

/// A sidebar row whose tile lifts and tips under the pointer, like a paper stamp.
private struct SidebarRow: View {
    let page: Page
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lifted = isHovered && !reduceMotion
        Label { Text(page.title) } icon: {
            PageIcon(page: page)
                .rotationEffect(.degrees(lifted ? -8 : 0))
                .offset(y: lifted ? -1.5 : 0)
                .shadow(color: .black.opacity(lifted ? 0.35 : 0), radius: 2, y: 2)
                .animation(Motion.lift, value: lifted)
        }
        .onHover { isHovered = $0 }
    }
}
