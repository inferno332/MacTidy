// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Edge-to-edge 2-column ruled metrics grid for the menu bar HUD (zero floating cards).
struct MetricCards: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let open: (Page) -> Void

    private enum Cell: Identifiable {
        case cpu(Double)
        case gpu(Double)
        case memory(LiveMetrics.Usage)
        case disk(LiveMetrics.Usage)
        case battery(LiveMetrics.Battery)
        case network(LiveMetrics.Network)

        var id: String {
            switch self {
            case .cpu: "cpu"
            case .gpu: "gpu"
            case .memory: "memory"
            case .disk: "disk"
            case .battery: "battery"
            case .network: "network"
            }
        }
    }

    var body: some View {
        let cells = availableCells
        let rule = Surface.hairline(scheme)

        if !cells.isEmpty {
            let rows = stride(from: 0, to: cells.count, by: 2).map { index in
                (cells[index], index + 1 < cells.count ? cells[index + 1] : nil)
            }
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, pair in
                    HStack(spacing: 0) {
                        cellView(pair.0)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        if let right = pair.1 {
                            Rectangle().fill(rule).frame(width: 1)
                            cellView(right)
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
                }
            }
        }
    }

    private var availableCells: [Cell] {
        guard let metrics = live.metrics else { return [] }
        var result: [Cell] = []
        if let cpu = metrics.cpuPercent { result.append(.cpu(cpu)) }
        if let gpu = metrics.gpuPercent { result.append(.gpu(gpu)) }
        if let memory = metrics.memory { result.append(.memory(memory)) }
        if let disk = metrics.disk { result.append(.disk(disk)) }
        if let battery = metrics.battery { result.append(.battery(battery)) }
        if let network = metrics.network { result.append(.network(network)) }
        return result
    }

    @ViewBuilder private func cellView(_ cell: Cell) -> some View {
        switch cell {
        case .cpu(let cpu):
            link(.processes) {
                MetricCard(title: "CPU", symbol: "cpu", color: .softBlue, percent: cpu,
                           detail: String(localized: "\(ProcessInfo.processInfo.processorCount) cores"))
            }
        case .gpu(let gpu):
            link(.status) {
                MetricCard(title: "GPU", symbol: "display", color: .softViolet, percent: gpu, detail: String(localized: "Graphics"))
            }
        case .memory(let memory):
            link(.processes, note: memoryNote) {
                MetricCard(title: String(localized: "Memory"), symbol: "memorychip", color: .softRose, percent: memory.percent,
                           detail: "\(memoryBytes(memory.used)) / \(memoryBytes(memory.total))")
            }
        case .disk(let disk):
            link(.disk) {
                MetricCard(title: String(localized: "Disk"), symbol: "internaldrive", color: .softTeal, percent: disk.percent,
                           detail: String(localized: "\(bytes(disk.free)) left"))
            }
        case .battery(let battery):
            link(.status) {
                MetricCard(title: String(localized: "Battery"), symbol: battery.isCharging ? "bolt.fill" : "battery.75percent", color: .softGreen,
                           percent: Double(battery.percent),
                           detail: battery.isFull ? String(localized: "Full") : battery.isCharging ? String(localized: "Charging") : battery.isPluggedIn ? String(localized: "Plugged in, not charging") : String(localized: "On battery"),
                           isLowBad: true)
            }
        case .network(let network):
            link(.status) { compactNetwork(network) }
        }
    }

    /// A cell leads to the page with more about it.
    private func link(_ page: Page, note: String? = nil, @ViewBuilder label: () -> some View) -> some View {
        RuledMetricButton(action: { open(page) }, label: label)
            .help([note, String(localized: "Open \(page.title)")].compactMap(\.self).joined(separator: "\n"))
    }

    private var memoryNote: String? {
        guard let memory = live.details?.memory else { return nil }
        let pressure = switch memory.pressure {
        case .normal: String(localized: "Normal")
        case .warning: String(localized: "Tight")
        case .critical: String(localized: "Overloaded")
        }
        return [String(localized: "Memory pressure: \(pressure)"), String(localized: "Swap on disk: \(memoryBytes(memory.swapUsed))")].joined(separator: "\n")
    }

    private func compactNetwork(_ network: LiveMetrics.Network) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return VStack(alignment: .leading, spacing: 5) {
            Text(String(localized: "Network").uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(muted)
            Label(shortRate(network.bytesIn), systemImage: "arrow.down")
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(ink)
                .accessibilityLabel("Download \(shortRate(network.bytesIn))")
            Label(shortRate(network.bytesOut), systemImage: "arrow.up")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(muted)
                .accessibilityLabel("Upload \(shortRate(network.bytesOut))")
        }
        .monospacedDigit()
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct RuledMetricButton<Content: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Content
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            label
                .background(isHovered ? Surface.ink(scheme).opacity(0.045) : Color.clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
