// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Apple's network test, with the last result kept between launches.
struct SpeedTestCard: View {
    let model: ToolsModel
    @Environment(LiveModel.self) private var live

    var body: some View {
        ToolCard(title: String(localized: "Network Speed Test"), note: String(localized: "Uses Apple's tool and servers. Takes about 15 seconds and uses data."),
                 symbol: "speedometer", color: .green) {
            if model.isTestingSpeed {
                ProgressView().controlSize(.small)
                Button("Cancel", action: model.cancelSpeedTest)
            } else {
                Button(model.speed == nil ? "Measure" : "Measure Again") { model.startSpeedTest(network: live.connection) }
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
            HStack(spacing: 40) {
                figure(String(localized: "Download"), megabits(record.result.download), "Mbps", .indigo)
                figure(String(localized: "Upload"), megabits(record.result.upload), "Mbps", .pink)
                if let latency = record.result.latency { figure(String(localized: "Latency"), Int(latency).formatted(), "ms", .orange) }
                if let rpm = record.result.responsiveness, let level = record.result.level {
                    figure(String(localized: "Responsiveness"), level.name, "\(Int(rpm).formatted()) RPM", .teal)
                        .help("How many round trips fit in a minute while the line is busy. Higher is better for calls and games.")
                }
            }
            Text(caption(record)).font(.callout).foregroundStyle(.secondary)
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
                    Text(item.isTunnel ? "VPN (\(item.interface))" : item.interface).foregroundStyle(.secondary)
                    Text(item.address).monospacedDigit().textSelection(.enabled)
                }
                .font(.callout)
            }
        }
    }

    private func megabits(_ value: Double) -> String { (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) }

    private func figure(_ name: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(.title, design: .rounded, weight: .semibold)).foregroundStyle(color).monospacedDigit()
                Text(unit).foregroundStyle(.secondary)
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
