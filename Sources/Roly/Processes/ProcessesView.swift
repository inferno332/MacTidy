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
    /// The app just clicked in the scene, until the list has scrolled to it.
    @State private var revealed: ProcessGroup.ID?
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
                            prompt: String(localized: "Search name, PID, or :port"),
                            width: isTableExpanded ? 196 : 156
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
                    revealed: $revealed,
                    compactColumns: !isTableExpanded
                )
            }
        } wideStage: {
            CottonOverviewStage(
                cpuPercent: metrics?.cpuPercent ?? 0,
                memoryPercent: metrics?.memory?.percent ?? 0,
                diskPercent: metrics?.disk?.percent ?? 0,
                labels: labels
            ) { part in
                switch part {
                case .parcels, .memory: reveal(heaviest)
                case .papers, .cpu: reveal(model.topCPU.first)
                case .roly, .disk: break
                }
            }
        }
        .onChange(of: search) { _, q in
            if !q.isEmpty && !isTableExpanded {
                withMotion(Motion.settle) { isTableExpanded = true }
            }
        }
        .refreshCommand(String(localized: "Refresh"), isEnabled: true) { Task { await model.refresh() } }
        .task { await model.watch() }
    }

    private var heaviest: ProcessGroup? { model.groups.max { $0.memory < $1.memory } }

    /// The parcel is the app that takes the most memory, the papers the one that keeps the processor busy.
    private var labels: [OfficePart: SceneItem] {
        var labels: [OfficePart: SceneItem] = [:]
        // The ids name the place, so a label stays put while the app in it changes.
        if let heaviest {
            labels[.parcels] = SceneItem(id: "memory", title: heaviest.name, detail: shortMemory(heaviest.memory),
                                         hint: String(localized: "Uses the most memory. Show it in the list."))
        }
        if let busiest = model.topCPU.first, busiest.cpu >= 1 {
            labels[.papers] = SceneItem(id: "cpu", title: busiest.name, detail: "CPU \(Int(busiest.cpu.rounded()))%",
                                        hint: String(localized: "Uses the most CPU. Show it in the list."))
        }
        return labels
    }

    private func reveal(_ group: ProcessGroup?) {
        guard let group else { return }
        search = ""
        isGrouped = true
        revealed = group.id
    }
}
