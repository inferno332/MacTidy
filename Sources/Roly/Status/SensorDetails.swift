// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

private func degrees(_ value: Double) -> String { Temperature.text(value) }

struct CPUDetails: View {
    let details: DetailMetrics?

    var body: some View {
        let cores = details?.cores ?? []
        let efficiency = cores.count(where: \.isEfficiency), performance = cores.count - efficiency
        TrendChart(series: .cpu, color: .softBlue, full: 100) { "\(Int($0.rounded()))%" }
        if !cores.isEmpty {
            CoreBars(cores: cores, height: 56).frame(height: 56)
            HStack(spacing: 12) {
                legend(String(localized: "Performance"), .softBlue)
                if efficiency > 0 { legend(String(localized: "Efficiency"), .softBlue.opacity(0.45)) }
            }
            .font(.caption).foregroundStyle(.secondary)
            Divider()
        }
        DetailRow(name: String(localized: "Cores"), value: efficiency > 0
                  ? String(localized: "\(performance) performance + \(efficiency) efficiency")
                  : String(localized: "\(ProcessInfo.processInfo.processorCount) cores"))
        if let loads = details?.loads, loads.count == 3 {
            DetailRow(name: String(localized: "Load over 1, 5, 15 min"),
                      value: loads.map { $0.formatted(.number.precision(.fractionLength(1))) }.joined(separator: " · "))
        }
        if let heat = details?.cpuTemperature { DetailRow(name: String(localized: "Temperature"), value: degrees(heat)) }
    }

    private func legend(_ name: String, _ color: Color) -> some View {
        HStack(spacing: 4) { Circle().fill(color).frame(width: 7, height: 7); Text(name) }
    }
}

struct GPUDetails: View {
    let load: Double?
    let temperature: Double?
    let cores: Int?

    var body: some View {
        TrendChart(series: .gpu, color: .softViolet, full: 100) { "\(Int($0.rounded()))%" }
        if let load { DetailRow(name: String(localized: "In use"), value: "\(Int(load.rounded()))%") }
        if let temperature { DetailRow(name: String(localized: "Temperature"), value: degrees(temperature)) }
        if let cores { DetailRow(name: String(localized: "Cores"), value: cores.formatted()) }
    }
}

struct NetworkDetails: View {
    let connection: String?
    let peakReceived: Double
    let peakSent: Double
    @State private var addresses: [NetworkAddress] = []
    @State private var signal: Int?

    var body: some View {
        TrendChart(series: .received, color: .softTeal, title: String(localized: "Download"), format: shortRate)
        DetailRow(name: String(localized: "Connection"), value: connection ?? "–")
        if let address = addresses.first(where: { !$0.isTunnel }) {
            DetailRow(name: String(localized: "Address on this network"), value: address.address)
        }
        DetailRow(name: String(localized: "VPN"), value: addresses.contains(where: \.isTunnel) ? String(localized: "On") : String(localized: "Off"))
        if let signal { DetailRow(name: String(localized: "Wi-Fi signal"), value: "\(text(for: WiFiSignal(dBm: signal))) (\(signal) dBm)") }
        Divider()
        DetailRow(name: String(localized: "Fastest download"), value: shortRate(peakReceived))
        DetailRow(name: String(localized: "Fastest upload"), value: shortRate(peakSent))
            .task {
                addresses = NetworkAddress.current()
                signal = WiFiSignal.current()
            }
    }

    private func text(for signal: WiFiSignal) -> String {
        switch signal {
        case .strong: String(localized: "Strong")
        case .fair: String(localized: "Fair")
        case .weak: String(localized: "Weak")
        }
    }
}

struct CoolingDetails: View {
    let details: DetailMetrics?
    let cpuPeak: Double?

    var body: some View {
        TrendChart(series: .heat, color: .orange, title: String(localized: "CPU"), full: 110, format: degrees)
        if let heat = details?.cpuTemperature { DetailRow(name: String(localized: "CPU"), value: degrees(heat)) }
        if let heat = details?.gpuTemperature { DetailRow(name: String(localized: "GPU"), value: degrees(heat)) }
        if let heat = details?.battery?.temperature { DetailRow(name: String(localized: "Battery"), value: degrees(heat)) }
        if let cpuPeak { DetailRow(name: String(localized: "Highest CPU in 5 min"), value: degrees(cpuPeak)) }
        let fans = details?.fans ?? []
        if !fans.isEmpty {
            Divider()
            ForEach(Array(fans.enumerated()), id: \.offset) { index, speed in
                DetailRow(name: fans.count > 1 ? String(localized: "Fan \(index + 1)") : String(localized: "Fan"),
                          value: "\(Int(speed.rounded()).formatted()) \(String(localized: "RPM"))")
            }
        }
    }
}
