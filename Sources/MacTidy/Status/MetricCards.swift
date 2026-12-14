// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The short version for the menu bar panel.
struct MetricCards: View {
    @Environment(LiveModel.self) private var live

    var body: some View {
        if let metrics = live.metrics {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                if let cpu = metrics.cpuPercent {
                    MetricCard(title: "CPU", symbol: "cpu", color: .blue, percent: cpu,
                               detail: String(localized: "\(ProcessInfo.processInfo.processorCount) cores"))
                }
                if let gpu = metrics.gpuPercent {
                    MetricCard(title: "GPU", symbol: "display", color: .purple, percent: gpu, detail: String(localized: "Graphics"))
                }
                if let memory = metrics.memory {
                    MetricCard(title: String(localized: "Memory"), symbol: "memorychip", color: .orange, percent: memory.percent,
                               detail: "\(memoryBytes(memory.used)) / \(memoryBytes(memory.total))")
                }
                if let disk = metrics.disk {
                    MetricCard(title: String(localized: "Disk"), symbol: "internaldrive", color: .teal, percent: disk.percent,
                               detail: String(localized: "\(bytes(disk.total - disk.used)) left"))
                }
                if let battery = metrics.battery {
                    MetricCard(title: String(localized: "Battery"), symbol: battery.isCharging ? "bolt.fill" : "battery.75percent", color: .green,
                               percent: Double(battery.percent),
                               detail: battery.isFull ? String(localized: "Full") : battery.isCharging ? String(localized: "Charging") : battery.isPluggedIn ? String(localized: "Plugged in, not charging") : String(localized: "On battery"),
                               isLowBad: true)
                }
                if let network = metrics.network { compactNetwork(network) }
            }
        }
    }

    private func compactNetwork(_ network: LiveMetrics.Network) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Network", systemImage: "network").foregroundStyle(.secondary)
            Label(shortRate(network.bytesIn), systemImage: "arrow.down").accessibilityLabel("Download \(shortRate(network.bytesIn))")
            Label(shortRate(network.bytesOut), systemImage: "arrow.up").accessibilityLabel("Upload \(shortRate(network.bytesOut))")
        }
        .monospacedDigit()
        .card()
    }
}
