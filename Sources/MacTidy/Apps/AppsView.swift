// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct AppsView: View {
    enum Order: String, CaseIterable, Identifiable {
        case name, size, lastUsed
        var id: Self { self }
        var title: LocalizedStringKey {
            switch self {
            case .name: "Name"
            case .size: "Size"
            case .lastUsed: "Least Recently Used"
            }
        }
    }

    @Environment(HistoryStore.self) private var history
    @Bindable var model: AppsModel
    @State private var search = ""
    @State private var order = Order.name
    @State private var showsUnusedOnly = false

    var body: some View {
        let apps = visible, unknown = showsUnusedOnly ? apps.filter { usage($0) == .unknown } : []
        VStack(spacing: 0) {
            if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding(20) }
            if let message = model.message { ErrorBanner(message: message).padding(20) }
            HSplitView {
                List(selection: $model.selectedIDs) {
                    rows(showsUnusedOnly ? apps.filter { usage($0) == .unused } : apps)
                    if !unknown.isEmpty {
                        Section("Last use unknown") { rows(unknown) }
                    }
                }
                .disabled(model.isMoving)
                .frame(minWidth: 300, idealWidth: 340, maxWidth: 420)
                .overlay {
                    if model.isLoading && model.apps.isEmpty {
                        ProgressView()
                    } else if apps.isEmpty && !search.isEmpty {
                        ContentUnavailableView.search(text: search)
                    } else if apps.isEmpty && showsUnusedOnly {
                        ContentUnavailableView("No unused apps", systemImage: "checkmark.circle")
                    }
                }
                // An overlay has no size of its own, so a new selection cannot move the divider.
                Color.clear
                    .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        if model.isBatch { BatchUninstallView(model: model) } else { LeftoversView(model: model) }
                    }
            }
            if let app = model.selected {
                TrashBar(count: model.removalCount, size: model.selectedSize,
                         isWorking: model.isMoving || model.isFindingLeftovers, question: model.keepsApp ? String(localized: "Remove the data of \(app.name)?") : String(localized: "Uninstall \(app.name)?")) {
                    await model.uninstall(using: history)
                }
            } else if model.isBatch {
                let plan = model.plan
                TrashBar(count: plan.count, size: plan.size,
                         isWorking: model.isMoving || model.isFindingLeftovers,
                         question: String(localized: "Uninstall \(plan.removable.count) apps?")) {
                    await model.uninstall(plan, using: history)
                }
            }
        }
        .searchable(text: $search, prompt: "Search apps")
        .toolbar {
            Picker("Sort", selection: $order) {
                ForEach(Order.allCases) { Text($0.title) }
            }
            .help("Change the order of the app list")
            Toggle("Not opened in 6 months", isOn: $showsUnusedOnly)
                .toggleStyle(.button)
                .help("Show only apps you have not opened in 6 months, and apps whose last use macOS does not know")
        }
        .navigationSubtitle(model.apps.isEmpty ? "Searching…" : "\(apps.count) apps")
        .refreshCommand(String(localized: "Refresh"), isEnabled: !model.isLoading && !model.isMoving) { Task { await model.load() } }
        .task { await model.load() }
        .task(id: model.selectedIDs) { await model.findLeftovers() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in model.checkRunning() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in model.checkRunning() }
    }

    private func rows(_ apps: [InstalledApp]) -> some View {
        ForEach(apps) { AppRow(app: $0, size: model.sizes[$0.id]) }
    }

    private func usage(_ app: InstalledApp) -> InstalledApp.Usage { app.usage(isRunning: model.isRunning(app)) }

    private var visible: [InstalledApp] {
        let found = model.apps.filter {
            (search.isEmpty || $0.name.localizedStandardContains(search)) && (!showsUnusedOnly || usage($0) != .recent)
        }
        return switch order {
        case .name: found
        case .size: found.sorted { model.sizes[$0.id] ?? 0 > model.sizes[$1.id] ?? 0 }
        // Unknown goes last: it is no sign that an app is unused.
        case .lastUsed: found.sorted { $0.lastUsed ?? .distantFuture < $1.lastUsed ?? .distantFuture }
        }
    }
}
