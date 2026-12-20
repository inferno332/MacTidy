// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The busiest apps in the menu bar panel. An app can be quit from it.
struct TopProcessesCard: View {
    let model: ProcessesModel
    @State private var order = AppUsageList.Order.cpu
    @State private var request: StopRequest?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let warn = Surface.warn(scheme)
        let rule = Surface.edge(scheme)

        if !model.groups.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(String(localized: "Top Processes").uppercased())
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(ink)
                    Spacer()
                    Picker("Sort by", selection: $order) {
                        Text("CPU").tag(AppUsageList.Order.cpu)
                        Text("Memory").tag(AppUsageList.Order.memory)
                    }
                    .pickerStyle(.segmented).labelsHidden().controlSize(.small).fixedSize()
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) { Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1) }

                ForEach(top) { group in
                    HStack(spacing: 8) {
                        AppIcon(url: group.appURL, fallback: "gearshape", size: 16)
                        Text(group.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        Spacer()
                        FillBar(
                            value: order == .cpu ? min(group.cpu / 100.0, 1.0) : min(Double(group.memory) / 4_000_000_000.0, 1.0),
                            color: order == .cpu && group.cpu >= 60 ? warn : ink,
                            height: 5
                        )
                        .frame(width: 44)
                        Text(value(of: group))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(order == .cpu && group.cpu >= 60 ? warn : Surface.muted(scheme))
                            .frame(width: 44, alignment: .trailing)
                        Menu {
                            Button("Quit…") { request = .init(name: group.name, process: group.main, force: false) }
                            Button("Force Quit…") { request = .init(name: group.name, process: group.main, force: true) }
                        } label: { Image(systemName: "ellipsis") }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                        .disabled(!group.main.canStop)
                        .accessibilityLabel("Actions for \(group.name)")
                    }
                    .padding(.vertical, 2)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 0.5) }
                }
                if let error = model.error { ErrorBanner(message: error) }
                StopResultBanner(model: model, request: $request, padding: 0)
            }
            .padding(10)
            .paperSheet(radius: 0)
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
