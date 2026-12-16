// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The busiest apps in the menu bar panel. An app can be quit from it.
struct TopProcessesCard: View {
    let model: ProcessesModel
    @State private var order = AppUsageList.Order.cpu
    @State private var request: StopRequest?

    var body: some View {
        if !model.groups.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Top Processes").font(.headline)
                    Spacer()
                    Picker("Sort by", selection: $order) {
                        Text("CPU").tag(AppUsageList.Order.cpu)
                        Text("Memory").tag(AppUsageList.Order.memory)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                ForEach(top) { group in
                    HStack(spacing: 8) {
                        AppIcon(url: group.appURL, fallback: "gearshape", size: 18)
                        Text(group.name).lineLimit(1)
                        Spacer()
                        Text(value(of: group)).monospacedDigit().foregroundStyle(.secondary)
                        Menu {
                            Button("Quit…") { request = .init(name: group.name, process: group.main, force: false) }
                            Button("Force Quit…") { request = .init(name: group.name, process: group.main, force: true) }
                        } label: { Image(systemName: "ellipsis") }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                        .disabled(!group.main.canStop)
                        .accessibilityLabel("Actions for \(group.name)")
                    }
                }
                if let error = model.error { ErrorBanner(message: error) }
                StopResultBanner(model: model, request: $request, padding: 0)
            }
            .card()
            .stopConfirmation($request, model: model)
        }
    }

    private var top: [ProcessGroup] {
        Array(model.groups.sorted { order == .cpu ? $0.cpu > $1.cpu : $0.memory > $1.memory }.prefix(4))
    }

    private func value(of group: ProcessGroup) -> String {
        order == .cpu ? "\(Int(group.cpu.rounded()))%" : shortMemory(group.memory)
    }
}
