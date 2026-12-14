// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Reads the live values on its own, so the app list below is not redrawn
/// every two seconds.
struct OverviewTiles: View {
    @Environment(LiveModel.self) private var live
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let metrics = live.metrics, details = live.details
        VStack(spacing: 12) {
            TileRow {
                ConditionTile(
                    uptime: details?.uptime,
                    advice: HealthAdvice.evaluate(disk: metrics?.disk, details: details, batteryCapacity: capacity,
                                                  brokenStartupItems: brokenStartupItems, newStartupItems: newStartupItems),
                    cpu: metrics?.cpuPercent ?? 0, memory: metrics?.memory?.percent ?? 0, disk: metrics?.disk?.percent ?? 0,
                    open: open)
                Tile(title: "CPU", symbol: "cpu", color: .blue, badge: degrees(details?.cpuTemperature),
                     number: percent(metrics?.cpuPercent), unit: "%", footnote: processorNote(details)) {
                    CoreBars(cores: details?.cores ?? [])
                }
                Tile(title: "GPU", symbol: "display", color: .purple, badge: degrees(details?.gpuTemperature),
                     number: percent(metrics?.gpuPercent), unit: "%", footnote: Self.gpuCores.map { String(localized: "\($0) cores") } ?? String(localized: "Graphics")) {
                    Sparkline(values: live.history[.gpu] ?? [], color: .purple)
                }
                memoryTile(details?.memory)
            }
            TileRow {
                if let battery = metrics?.battery {
                    BatteryTile(battery: battery, details: details?.battery, capacity: capacity,
                                devices: status?.bluetooth ?? [], history: live.history[.power] ?? [])
                }
                storageTile(metrics?.disk, details?.disk)
                networkTile(metrics?.network)
                coolingTile(details)
            }
        }
    }

    private static let gpuCores = LiveSampler.gpuCoreCount()
    private var capacity: Int? { status?.batteries?.first?.capacity }

    private func percent(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))" } ?? "–" }

    private func degrees(_ value: Double?) -> Badge? { value.map { .init(text: "\(Int($0.rounded()))°C", isWarning: $0 >= 95) } }

    private func processorNote(_ details: DetailMetrics?) -> String {
        let cores = String(localized: "\(ProcessInfo.processInfo.processorCount) cores")
        guard let load = details?.load else { return cores }
        return String(localized: "\(cores) · load \(load.formatted(.number.precision(.fractionLength(1))))")
    }

    private func memoryTile(_ memory: DetailMetrics.Memory?) -> some View {
        let isTight = memory.map { $0.pressure != .normal } ?? false
        return TileButton(title: String(localized: "Memory")) {
            Tile(
                title: String(localized: "Memory"), symbol: "memorychip", color: .orange,
                badge: memory.map { .init(text: $0.pressure == .critical ? String(localized: "Overloaded") : isTight ? String(localized: "Tight") : String(localized: "Normal"), isWarning: isTight) },
                number: percent(memory.map { Double($0.used) / Double($0.total) * 100 }), unit: "%",
                footnote: memory.map { "\(memoryBytes($0.used)) · swap \(memoryBytes($0.swapUsed))" } ?? " "
            ) {
                Sparkline(values: live.history[.memory] ?? [], color: .orange)
            }
            .help(memory.map {
                [
                    String(localized: "Apps \(memoryBytes($0.app))"),
                    String(localized: "System \(memoryBytes($0.wired))"),
                    String(localized: "Compressed \(memoryBytes($0.compressed))"),
                    String(localized: "Cached files \(memoryBytes($0.cached))"),
                    String(localized: "Free \(memoryBytes($0.free))"),
                ].joined(separator: "\n")
            } ?? "")
        } details: {
            if let memory { MemoryDetails(memory: memory) }
        }
    }

    private func storageTile(_ disk: LiveMetrics.Usage?, _ activity: DetailMetrics.DiskActivity?) -> some View {
        let free = shortBytes(Double(disk.map { $0.total - $0.used } ?? 0)), total = shortBytes(Double(disk?.total ?? 0))
        return TileButton(title: String(localized: "Disk")) {
            Tile(
                title: String(localized: "Free"), symbol: "internaldrive", color: .teal, badge: .init(text: "\(total.number) \(total.unit)"),
                number: free.number, unit: free.unit,
                footnote: activity.map { String(localized: "Read \(shortRate($0.read)) · write \(shortRate($0.written))") } ?? " "
            ) {
                FillBar(value: (disk?.percent ?? 0) / 100, color: .teal)
            }
            .help(disk.map { "Includes \(bytes($0.purgeable)) that macOS clears when needed." } ?? "")
        } details: {
            if let disk { StorageDetails(disk: disk) }
        }
    }

    private func networkTile(_ network: LiveMetrics.Network?) -> some View {
        let down = shortBytes(network?.bytesIn ?? 0)
        let received = live.history[.received] ?? [], sent = live.history[.sent] ?? []
        let top = max(received.max() ?? 0, sent.max() ?? 0, 1024)
        return Tile(
            title: String(localized: "Network"), symbol: "network", color: .indigo, badge: live.connection.map { .init(text: $0) },
            number: down.number, unit: down.unit + "/s", footnote: String(localized: "Upload \(shortRate(network?.bytesOut ?? 0))")
        ) {
            ZStack {
                Sparkline(values: received, color: .indigo, maximum: top)
                Sparkline(values: sent, color: .pink, maximum: top)
            }
        }
    }

    private func coolingTile(_ details: DetailMetrics?) -> some View {
        let state = ProcessInfo.processInfo.thermalState
        let fan = details?.fans.max()
        let heat = details?.cpuTemperature
        return Tile(
            title: fan == nil ? String(localized: "Temperature") : String(localized: "Fan"), symbol: fan == nil ? "thermometer.medium" : "fan", color: .pink,
            badge: .init(text: state == .nominal ? String(localized: "Cool") : state == .fair ? String(localized: "Warm") : String(localized: "Hot"), isWarning: state != .nominal),
            number: (fan ?? heat).map { Int($0.rounded()).formatted() } ?? "–", unit: fan == nil ? "°C" : String(localized: "RPM"),
            footnote: fan == 0 ? String(localized: "Fan is resting") : String(localized: "Managed by macOS")
        ) {
            Sparkline(values: live.history[.heat] ?? [], color: .pink)
        }
        .help("The chart shows the CPU temperature.")
    }
}

struct CoreBars: View {
    let cores: [DetailMetrics.Core]

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            // Fast cores first, as the two kinds have their own colour.
            ForEach(Array((cores.filter { !$0.isEfficiency } + cores.filter(\.isEfficiency)).enumerated()), id: \.offset) { _, core in
                RoundedRectangle(cornerRadius: 3)
                    .fill((core.isEfficiency ? Color.teal : .blue).gradient)
                    .frame(height: max(34 * core.load / 100, 3))
                    .frame(maxWidth: .infinity)
                    .help(name(of: core, hasKinds: cores.contains(where: \.isEfficiency)))
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func name(of core: DetailMetrics.Core, hasKinds: Bool) -> String {
        let load = Int(core.load.rounded())
        // Intel Macs have one kind of core.
        guard hasKinds else { return String(localized: "Core: \(load)%") }
        return core.isEfficiency ? String(localized: "Efficiency core: \(load)%") : String(localized: "Performance core: \(load)%")
    }
}

struct FillBar: View {
    /// From 0 to 1.
    let value: Double
    let color: Color
    var height: CGFloat = 10

    var body: some View {
        Capsule().fill(.primary.opacity(0.08))
            .overlay(alignment: .leading) {
                GeometryReader { Capsule().fill(color.gradient).frame(width: $0.size.width * min(max(value, 0), 1)) }
            }
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
