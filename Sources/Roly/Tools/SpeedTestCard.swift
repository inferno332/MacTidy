// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Apple's network test, with the last result kept between launches.
struct SpeedTestCard: View {
    let model: ToolsModel
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ToolCard(title: String(localized: "Network Speed Test"), note: String(localized: "Uses Apple's tool and servers. Takes about 15 seconds and uses data."),
                 symbol: "speedometer", color: .softGreen) {
            if model.isTestingSpeed {
                ProgressView().controlSize(.small)
                Button("Cancel", action: model.cancelSpeedTest).ledgerButton()
            } else {
                Button(model.speed == nil ? "Measure" : "Measure Again") { model.startSpeedTest(network: live.connection) }
                    .ledgerButton()
            }
        } content: {
            if let record = model.speed {
                result(record)
            }
            if !model.addresses.isEmpty { addresses }
        }
    }

    private func result(_ record: SpeedRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 20) {
                figure(String(localized: "Download"), megabits(record.result.download), "Mbps")
                figure(String(localized: "Upload"), megabits(record.result.upload), "Mbps")
                if let latency = record.result.latency { figure(String(localized: "Latency"), Int(latency).formatted(), "ms") }
                if let rpm = record.result.responsiveness, let level = record.result.level {
                    figure(String(localized: "Responsiveness"), level.name, String(localized: "\(Int(rpm).formatted()) / min"))
                        .help("How many round trips fit in a minute while the line is busy. Higher is better for calls and games.")
                }
            }
            Text(caption(record))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Surface.muted(scheme))
        }
        .opacity(model.isTestingSpeed ? 0.5 : 1)
    }

    private func caption(_ record: SpeedRecord) -> String {
        let date = record.date.formatted(date: .abbreviated, time: .shortened)
        return record.network.map { String(localized: "Last measured \(date) on \($0)") } ?? String(localized: "Last measured \(date)")
    }

    private var addresses: some View {
        FlowLayout(spacing: 16) {
            ForEach(model.addresses) { item in
                HStack(spacing: 6) {
                    Text(interfaceLabel(for: item)).foregroundStyle(Surface.muted(scheme))
                    Text(item.address).foregroundStyle(Surface.ink(scheme)).monospacedDigit().textSelection(.enabled)
                }
                .font(.callout)
            }
        }
    }

    private func interfaceLabel(for item: NetworkAddress) -> String {
        if item.isTunnel { return "VPN (\(item.interface))" }
        if item.interface == "en0", let connection = live.connection { return "\(connection) (\(item.interface))" }
        return item.interface
    }

    private func megabits(_ value: Double) -> String { (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) }

    private func figure(_ name: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name.uppercased())
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(Surface.muted(scheme))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).figure(value, size: .system(size: 20, weight: .heavy)).foregroundStyle(Surface.ink(scheme))
                Text(unit)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Surface.muted(scheme))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private extension SpeedResult.Level {
    var name: String {
        switch self {
        case .low: String(localized: "Low")
        case .medium: String(localized: "Medium")
        case .high: String(localized: "High")
        }
    }
}
