// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The whole Mac on one screen: readings on top, the apps behind them below.
struct StatusView: View {
    @Environment(LiveModel.self) private var live
    let model: StatusModel
    let startup: StartupModel
    let processes: ProcessesModel
    let open: (Page) -> Void

    var body: some View {
        VStack(spacing: 12) {
            OverviewHero(status: model.status, isChecking: model.isLoading, brokenStartupItems: startup.items.count(where: \.isProgramMissing),
                         newStartupItems: startup.newLabels.count, open: open)
            if let error = model.error { ErrorBanner(message: error) }
            OverviewTiles(status: model.status, brokenStartupItems: startup.items.count(where: \.isProgramMissing),
                          newStartupItems: startup.newLabels.count, open: open)
            AppUsageList(model: processes, search: "", startup: startup.items, top: .init(count: 5) { open(.processes) })
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        // Nothing scrolls under the toolbar here, so it needs no band of its own.
        .toolbarBackground(.hidden, for: .windowToolbar)
        .navigationSubtitle(subtitle)
        .refreshCommand(String(localized: "Check Again"), isEnabled: !model.isLoading) { Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await startup.load() } }
        .onAppear { live.showsDetails = true }
        .onDisappear { live.showsDetails = false }
        .task { await processes.watch() }
        .task {
            await startup.load()
            // Each check costs seconds of CPU time, so coming back reuses the last one.
            if model.status == nil { await model.refresh() }
        }
    }

    private var subtitle: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(version.majorVersion).\(version.minorVersion)"
    }
}
