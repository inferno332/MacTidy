// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// The busiest apps in the menu bar panel, rendered edge-to-edge with crisp ink rules.
struct TopProcessesCard: View {
    let model: ProcessesModel
    @State private var order = AppUsageList.Order.cpu
    @State private var request: StopRequest?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let warn = Surface.warn(scheme)

        if !model.groups.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(String(localized: "Top Processes").uppercased())
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(ink)
                    Spacer()
                    LedgerSegmentedControl(
                        selection: $order,
                        options: [
                            (.cpu, String(localized: "CPU")),
                            (.memory, String(localized: "Memory")),
                        ]
                    )
                    .accessibilityLabel("Sort by")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }

                ForEach(top) { group in
                    HStack(spacing: 8) {
                        AppIcon(url: group.appURL, fallback: "gearshape", size: 16)
                        Text(group.name)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(ink)
                            .lineLimit(1)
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
                        } label: {
                            // Taller than the row's text, without making the row taller.
                            Image(systemName: "ellipsis").frame(width: 24, height: 24, alignment: .trailing).contentShape(.rect)
                        }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                        .padding(.vertical, -4)
                        .disabled(!group.main.canStop)
                        .accessibilityLabel("Actions for \(group.name)")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
                if let error = model.error { ErrorBanner(message: error, showsFrame: false) }
                StopResultBanner(model: model, request: $request, padding: 14)
            }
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
