// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The overview's list, with room to show every process on its own.
struct ProcessesView: View {
    let model: ProcessesModel
    let startup: [StartupItem]
    @State private var search = ""
    @AppStorage("processesGrouped") private var isGrouped = true

    var body: some View {
        VStack(spacing: 0) {
            if !model.groups.isEmpty && search.isEmpty {
                ControlRoom(model: model).padding([.horizontal, .top], 20).padding(.bottom, 8)
            }
            AppUsageList(model: model, search: search, startup: startup, isGrouped: isGrouped)
                .padding(.horizontal, 16)
        }
            .searchable(text: $search, prompt: "Search by name or PID, or :3000 for a port")
            .toolbar {
                Picker("Show", selection: $isGrouped) {
                    Text("Grouped").tag(true)
                    Text("All").tag(false)
                }
                .pickerStyle(.segmented)
                .help("Group helpers with their app, or list every process")
            }
            .navigationSubtitle("\(model.processes.count) processes")
            .refreshCommand(String(localized: "Refresh"), isEnabled: true) { Task { await model.refresh() } }
            .task { await model.watch() }
    }
}
