// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The short version for the menu bar panel.
struct MetricCards: View {
    @Environment(LiveModel.self) private var live
    let open: (Page) -> Void

    var body: some View {
        if let metrics = live.metrics {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                if let cpu = metrics.cpuPercent {
                    link(.processes) {
                        MetricCard(title: "CPU", symbol: "cpu", color: .softBlue, percent: cpu,
                                   detail: String(localized: "\(ProcessInfo.processInfo.processorCount) cores"))
                    }
                }
                if let gpu = metrics.gpuPercent {
                    link(.status) {
                        MetricCard(title: "GPU", symbol: "display", color: .softViolet, percent: gpu, detail: String(localized: "Graphics"))
                    }
                }
                if let memory = metrics.memory {
                    link(.processes, note: memoryNote) {
                        MetricCard(title: String(localized: "Memory"), symbol: "memorychip", color: .softRose, percent: memory.percent,
                                   detail: "\(memoryBytes(memory.used)) / \(memoryBytes(memory.total))")
                    }
                }
                if let disk = metrics.disk {
                    link(.disk) {
                        MetricCard(title: String(localized: "Disk"), symbol: "internaldrive", color: .softTeal, percent: disk.percent,
                                   detail: String(localized: "\(bytes(disk.free)) left"))
                    }
                }
                if let battery = metrics.battery {
                    link(.status) {
                        MetricCard(title: String(localized: "Battery"), symbol: battery.isCharging ? "bolt.fill" : "battery.75percent", color: .softGreen,
                                   percent: Double(battery.percent),
                                   detail: battery.isFull ? String(localized: "Full") : battery.isCharging ? String(localized: "Charging") : battery.isPluggedIn ? String(localized: "Plugged in, not charging") : String(localized: "On battery"),
                                   isLowBad: true)
                    }
                }
                if let network = metrics.network { link(.status) { compactNetwork(network) } }
            }
        }
    }

    /// A card leads to the page with more about it.
    private func link(_ page: Page, note: String? = nil, @ViewBuilder label: () -> some View) -> some View {
        Button { open(page) } label: { label().contentShape(.rect(cornerRadius: 10)) }
            .buttonStyle(.pressable)
            .hoverLift(3)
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
        VStack(alignment: .leading, spacing: 6) {
            Label { Text("Network").foregroundStyle(.secondary) } icon: { Image(systemName: "network").foregroundStyle(Color.softBlue) }
            Label(shortRate(network.bytesIn), systemImage: "arrow.down").accessibilityLabel("Download \(shortRate(network.bytesIn))")
            Label(shortRate(network.bytesOut), systemImage: "arrow.up").accessibilityLabel("Upload \(shortRate(network.bytesOut))")
        }
        .monospacedDigit()
        .padding(12)
        .cardBackground()
    }
}
