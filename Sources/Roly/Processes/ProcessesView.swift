// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Processes page with the live Sliding Cotton Sheet (`46% / 54%` studio scene <-> `74% / 26%` wide
/// multi-column table where Roly peeks out along the right torn margin).
struct ProcessesView: View {
    let model: ProcessesModel
    let startup: [StartupItem]
    @State private var search = ""
    @AppStorage("processesGrouped") private var isGrouped = true
    @AppStorage("processesTableExpanded") private var isTableExpanded = true
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let metrics = live.metrics

        SlidingCottonSheet(mode: isTableExpanded ? .expandedTable : .split) {
            VStack(spacing: 0) {
                LedgerPageStrip(
                    icon: .windUpKey,
                    title: String(localized: "Processes"),
                    subtitle: isGrouped
                        ? String(localized: "\(model.processes.count) processes · \(model.groups.count) groups")
                        : String(localized: "\(model.processes.count) processes")
                ) {
                    HStack(spacing: 6) {
                        LedgerSearchField(
                            text: $search,
                            prompt: String(localized: "Search by name or PID, or :3000 for a port"),
                            width: isTableExpanded ? 240 : 156
                        )
                        if isTableExpanded {
                            LedgerSegmentedControl(
                                selection: $isGrouped,
                                options: [
                                    (true, String(localized: "Grouped")),
                                    (false, String(localized: "All")),
                                ]
                            )
                            .help("Group helpers with their app, or list every process")
                        }
                        CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                        LedgerRefreshButton(title: String(localized: "Refresh"), isEnabled: true) {
                            Task { await model.refresh() }
                        }
                    }
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                }

                AppUsageList(
                    model: model,
                    search: search,
                    startup: startup,
                    isGrouped: isGrouped,
                    compactColumns: !isTableExpanded
                )
            }
        } wideStage: {
            CottonOverviewStage(
                cpuPercent: metrics?.cpuPercent ?? 0,
                memoryPercent: metrics?.memory?.percent ?? 0,
                diskPercent: metrics?.disk?.percent ?? 0
            )
        }
        .onChange(of: search) { _, q in
            if !q.isEmpty && !isTableExpanded {
                withMotion(Motion.settle) { isTableExpanded = true }
            }
        }
        .refreshCommand(String(localized: "Refresh"), isEnabled: true) { Task { await model.refresh() } }
        .task { await model.watch() }
    }
}
