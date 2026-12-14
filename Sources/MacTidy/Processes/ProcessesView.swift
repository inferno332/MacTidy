// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct ProcessesView: View {
    @Bindable var model: ProcessesModel
    @State private var search = ""
    @State private var order = [KeyPathComparator(\RunningProcess.cpu, order: .reverse)]
    @State private var pending: StopRequest?

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.error { ErrorBanner(message: error).padding(20) }
            Table(visible, selection: $model.selection, sortOrder: $order) {
                TableColumn("Name", value: \.name) { process in
                    HStack(spacing: 8) {
                        AppIcon(url: process.appURL, fallback: "gearshape", size: 20)
                        Text(process.name).lineLimit(1)
                    }
                    .help(process.path)
                }
                .width(min: 200, ideal: 320)
                TableColumn("CPU", value: \.cpu) { process in
                    LoadCell(text: process.cpu.formatted(.number.precision(.fractionLength(1))) + "%",
                             share: process.cpu / 100, color: .blue)
                }
                .width(min: 100, ideal: 130)
                TableColumn("Memory", value: \.memory) { process in
                    LoadCell(text: shortMemory(process.memory), share: Double(process.memory) / Double(largest), color: .orange)
                }
                .width(min: 100, ideal: 130)
                TableColumn("PID", value: \.pid) { Text("\($0.pid, format: .number.grouping(.never))").monospacedDigit() }
                    .width(60)
            }
            .alternatingRowBackgrounds(.disabled)
            .contextMenu(forSelectionType: RunningProcess.ID.self) { ids in
                if let process = model.processes.first(where: { ids.contains($0.id) }) { menu(for: process) }
            }
            HStack {
                Text(status).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Button("Force Quit…") { ask(force: true) }.disabled(model.selected?.canStop != true)
                Button("Quit…") { ask(force: false) }.disabled(model.selected?.canStop != true)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .background(.primary.opacity(0.045))
        }
        .searchable(text: $search, prompt: "Search processes")
        .navigationSubtitle("\(visible.count) processes")
        .refreshCommand(String(localized: "Refresh"), isEnabled: true) { Task { await model.refresh() } }
        .task { await model.watch() }
        .stopConfirmation($pending, model: model)
    }

    @ViewBuilder private func menu(for process: RunningProcess) -> some View {
        if process.path.hasPrefix("/") {
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([process.appURL ?? URL(filePath: process.path)])
            }
        }
        if process.canStop {
            Divider()
            Button("Quit…") { pending = .init(name: process.name, process: process, force: false) }
            Button("Force Quit…") { pending = .init(name: process.name, process: process, force: true) }
        }
    }

    private func ask(force: Bool) {
        if let process = model.selected { pending = .init(name: process.name, process: process, force: force) }
    }

    private var status: String {
        guard let process = model.selected else { return String(localized: "Select a process to quit it.") }
        return process.canStop ? process.path : String(localized: "\(process.name) belongs to macOS or another user, so it is view only.")
    }

    private var largest: Int64 { max(model.processes.lazy.map(\.memory).max() ?? 1, 1) }

    private var visible: [RunningProcess] {
        let found = search.isEmpty ? model.processes : model.processes.filter {
            $0.name.localizedStandardContains(search) || String($0.pid) == search
        }
        return found.sorted(using: order)
    }
}

private struct LoadCell: View {
    let text: String
    let share: Double
    let color: Color
    var body: some View {
        HStack(spacing: 8) {
            Text(text).monospacedDigit().frame(width: 72, alignment: .trailing)
            Capsule().fill(color.opacity(0.15)).frame(height: 5)
                .overlay(alignment: .leading) {
                    GeometryReader { Capsule().fill(color).frame(width: $0.size.width * min(max(share, 0), 1)) }
                }
                .accessibilityHidden(true)
        }
    }
}
