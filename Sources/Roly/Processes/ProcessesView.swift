// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The overview's list, with room to show every process on its own.
struct ProcessesView: View {
    let model: ProcessesModel
    let startup: [StartupItem]
    @State private var search = ""
    @AppStorage("processesGrouped") private var isGrouped = true

    var body: some View {
        VStack(spacing: 0) {
            LedgerPageStrip(
                icon: .windUpKey,
                title: String(localized: "Processes"),
                subtitle: isGrouped
                    ? String(localized: "\(model.processes.count) processes · \(model.groups.count) groups")
                    : String(localized: "\(model.processes.count) processes")
            ) {
                HStack(spacing: 8) {
                    LedgerSearchField(
                        text: $search,
                        prompt: String(localized: "Search by name or PID, or :3000 for a port"),
                        width: 286
                    )
                    LedgerSegmentedControl(
                        selection: $isGrouped,
                        options: [
                            (true, String(localized: "Grouped")),
                            (false, String(localized: "All")),
                        ]
                    )
                    .help("Group helpers with their app, or list every process")
                    LedgerRefreshButton(title: String(localized: "Refresh"), isEnabled: true) {
                        Task { await model.refresh() }
                    }
                }
            }

            if !model.groups.isEmpty {
                ControlRoom(model: model, activeName: search) { name in
                    search = search.caseInsensitiveCompare(name) == .orderedSame ? "" : name
                }
            }
            AppUsageList(model: model, search: search, startup: startup, isGrouped: isGrouped)
        }
        .refreshCommand(String(localized: "Refresh"), isEnabled: true) { Task { await model.refresh() } }
        .task { await model.watch() }
    }
}
