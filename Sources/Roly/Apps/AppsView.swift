// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct AppsView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    @Bindable var model: AppsModel
    @Binding var page: Page
    let updatesCount: Int
    @State private var search = ""
    @AppStorage("appsOrder") private var order = AppOrder.size
    @AppStorage("appsAscending") private var ascending = false
    @State private var filter = AppFilter.all
    @State private var showsTools = false

    var body: some View {
        let apps = visible, unknown = filter == .unused ? apps.filter { usage($0) == .unknown } : []
        VStack(spacing: 0) {
            topStrip(count: apps.count)
            if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20).transition(.rise) }
            if let command = HomebrewRecord.uninstallCommand(model.staleCasks) { HomebrewNotice(command: command).padding([.horizontal, .top], 20) }
            if let message = model.message { ErrorBanner(message: message).padding([.horizontal, .top], 20) }
            HSplitView {
                VStack(spacing: 0) {
                    leftColumnControls
                    ScrollViewReader { proxy in
                        List(selection: $model.selectedIDs) {
                            rows(filter == .unused ? apps.filter { usage($0) == .unused } : apps)
                            if !unknown.isEmpty {
                                Section("Last use unknown") { rows(unknown) }
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .disabled(model.isMoving)
                        .onChange(of: model.selectedIDs) { _, ids in
                            guard ids.count == 1, let id = ids.first else { return }
                            // Only as far as needed: a row clicked in the list stays under the pointer.
                            withMotion(Motion.settle) { proxy.scrollTo(id) }
                        }
                    }
                    .overlay {
                        if model.isLoading && model.apps.isEmpty {
                            ProgressView()
                        } else if apps.isEmpty && !search.isEmpty {
                            ContentUnavailableView.search(text: search)
                        } else if apps.isEmpty && filter != .all && !model.apps.isEmpty {
                            ContentUnavailableView {
                                Label("No apps in “\(filter.title)”", systemImage: "line.3.horizontal.decrease.circle")
                            } actions: {
                                Button("Show All") { filter = .all }.ledgerButton()
                            }
                        }
                    }
                }
                .frame(minWidth: 260, idealWidth: 310, maxWidth: 440)
                // An overlay has no size of its own, so a new selection cannot move the divider.
                Color.clear
                    .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        if model.isBatch { BatchUninstallView(model: model) } else { LeftoversView(model: model) }
                    }
            }
            if let app = model.selected {
                TrashBar(count: model.removalCount, size: model.selectedSize,
                         isWorking: model.isMoving || model.isFindingLeftovers,
                         question: model.keepsApp ? String(localized: "Remove the data of \(app.displayName)?") : String(localized: "Uninstall \(app.displayName)?"),
                         warning: model.keepsApp ? String(localized: "The app stays, and starts like new the next time you open it.") : nil,
                         quitting: model.isSelectedRunning ? [app.displayName] : []) {
                    await model.uninstall(using: history)
                }
                .transition(.bottomBar)
            } else if model.isBatch {
                let plan = model.plan
                TrashBar(count: plan.count, size: plan.size,
                         isWorking: model.isMoving || model.isFindingLeftovers,
                         question: String(localized: "Uninstall \(plan.entries.count) apps?"),
                         quitting: plan.running.map(\.app.displayName)) {
                    await model.uninstall(plan, using: history)
                }
                .transition(.bottomBar)
            }
        }
        .motion(Motion.settle, value: model.selectedIDs.isEmpty)
        .motion(Motion.settle, value: model.result == nil)
        .sheet(isPresented: $showsTools) { CommandLineTools() }
        .refreshCommand(String(localized: "Refresh"), isEnabled: !model.isLoading && !model.isMoving) { Task { await model.load(refresh: true) } }
        .task { await model.load() }
        .task(id: model.selectedIDs) { await model.findLeftovers() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in model.checkRunning() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in model.checkRunning() }
    }

    private func topStrip(count: Int) -> some View {
        LedgerPageStrip {
            AppsSubPicker(page: $page, updatesCount: updatesCount, subtitle: subtitle(count: count))
        } trailing: {
            HStack(spacing: 8) {
                Button("Command Line Tools", systemImage: "terminal") { showsTools = true }
                    .ledgerGhostButton(compact: true)
                    .help("Show the tools installed with Homebrew")

                LedgerRefreshButton(
                    title: String(localized: "Refresh"),
                    isEnabled: !model.isLoading && !model.isMoving
                ) { Task { await model.load(refresh: true) } }
            }
        }
    }

    /// Scoped directly above the left app list so search, filter and sort sit over the rows they control.
    private var leftColumnControls: some View {

        return VStack(spacing: 8) {
            LedgerSearchField(text: $search, prompt: String(localized: "Search apps"), width: nil)

            HStack(spacing: 6) {
                LedgerMenuButton(title: filter.title, systemImage: "line.3.horizontal.decrease") {
                    ForEach(AppFilter.allCases) { item in
                        let matchingCount = filterCount(for: item)
                        Button {
                            filter = item
                        } label: {
                            let labelText = "\(item.title) (\(matchingCount))"
                            if item == filter {
                                Label(labelText, systemImage: "checkmark")
                            } else {
                                Text(labelText)
                            }
                        }
                    }
                }
                .help("Show only some of the apps")

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    LedgerMenuButton(title: order.title) {
                        ForEach(AppOrder.allCases) { item in
                            Button {
                                order = item
                                ascending = item == .name || item == .lastUsed
                            } label: {
                                if item == order {
                                    Label(item.title, systemImage: "checkmark")
                                } else {
                                    Text(item.title)
                                }
                            }
                        }
                    }
                    .help("Change the order of the app list")

                    Button {
                        ascending.toggle()
                    } label: {
                        Image(systemName: ascending ? "arrow.up" : "arrow.down")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .ledgerButton()
                    .help("Reverse the order of the app list")
                    .accessibilityLabel(ascending ? String(localized: "Ascending") : String(localized: "Descending"))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }
    }

    private func filterCount(for item: AppFilter) -> Int {
        model.apps.count { item.matches($0, isRunning: model.isRunning($0)) }
    }

    private func rows(_ apps: [InstalledApp]) -> some View {
        ForEach(apps) { app in
            AppRow(app: app, size: model.size(of: app), dataSize: model.dataSize(of: app), isRunning: model.isRunning(app)) {
                model.selectDataOnly(app)
            }
            .selectionWash(model.selectedIDs.contains(app.id))
        }
    }

    private func subtitle(count: Int) -> String {
        guard !model.apps.isEmpty else { return String(localized: "Searching…") }
        let isFiltered = count != model.apps.count
        if isFiltered {
            return String(localized: "\(count) of \(model.apps.count) apps")
        }
        guard let total = model.totalSize else { return String(localized: "\(count) apps") }
        return String(localized: "\(count) apps, \(bytes(total))")
    }

    private func usage(_ app: InstalledApp) -> InstalledApp.Usage { app.usage(isRunning: model.isRunning(app)) }

    private var visible: [InstalledApp] {
        let found = model.apps.filter {
            (search.isEmpty || $0.matches(search)) && filter.matches($0, isRunning: model.isRunning($0))
        }
        return AppListing.sorted(found, by: order, ascending: ascending, size: model.orderSize(of:))
    }
}
