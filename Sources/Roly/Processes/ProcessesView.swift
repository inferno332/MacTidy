// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The list of processes, beside a paper map of the same apps that changes with every reading.
struct ProcessesView: View {
    let model: ProcessesModel
    let startup: [StartupItem]
    @State private var search = ""
    /// The app just clicked on the map, until the list has scrolled to it.
    @State private var revealed: ProcessGroup.ID?
    @AppStorage("processesGrouped") private var isGrouped = true
    @AppStorage("processesTableExpanded") private var isTableExpanded = true
    @AppStorage("processSortKey") private var sortKey = ProcessSort.Key.memory
    @AppStorage("processSortAscending") private var sortAscending = false
    @State private var focus = MapFocus()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        SlidingCottonSheet(mode: isTableExpanded ? .expandedTable : .split, keepsStage: true) {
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
                        CottonSheetSlideButton(isTableExpanded: $isTableExpanded, showsMap: true)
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
                    focus: focus,
                    compactColumns: !isTableExpanded
                )
            }
        } wideStage: {
            PaperMapStage {
                VStack(spacing: 10) {
                    MapHeader(subject: subject, subjects: [.memory, .cpu])
                    UsageMap(model: model, startup: startup, measure: subject.wrappedValue == .cpu ? .cpu : .memory, focus: focus, reveal: reveal)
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

    /// The map shows what the list is sorted by, and the other way round.
    private var subject: Binding<MapSubject> {
        Binding { [.cpu, .power].contains(sortKey) ? .cpu : .memory } set: { (sortKey, sortAscending) = ($0 == .cpu ? .cpu : .memory, false) }
    }

    private func reveal(_ id: ProcessGroup.ID) {
        search = ""
        isGrouped = true
        revealed = id
    }
}
