// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct BatteryTile: View {
    let battery: LiveMetrics.Battery
    let details: DetailMetrics.Battery?
    /// As System Settings shows it; the live sensors only report a rounded 100.
    let capacity: Int?
    let devices: [SystemStatus.Device]
    let history: [Double]

    var body: some View {
        let isLow = battery.percent <= 10 && !battery.isPluggedIn
        TileButton(title: String(localized: "Battery")) {
            Tile(title: String(localized: "Battery"), symbol: battery.isPluggedIn ? "battery.100percent.bolt" : "battery.75percent",
                 color: isLow ? .red : .green, badge: capacity.map { .init(text: String(localized: "\($0)% health"), isWarning: $0 < 80) },
                 number: "\(battery.percent)", unit: "%", footnote: footnote) {
                HStack(spacing: 6) {
                    ForEach(accessories, id: \.name) { device in
                        RingGauge(value: Double(device.percent) / 100, color: .green, lineWidth: 3) {
                            Image(systemName: "headphones").font(.caption2)
                        }
                        .frame(width: 28, height: 28)
                        .help("\(device.name): \(device.percent)%")
                        .accessibilityElement()
                        .accessibilityLabel("\(device.name): \(device.percent)%")
                    }
                    if let cycles = details?.cycles { Text("\(cycles) cycles").font(.callout).foregroundStyle(.secondary) }
                }
            } chart: {
                Sparkline(values: history, color: .green, maximum: max((history.max() ?? 0) * 1.2, 20))
            }
            .help("The chart shows the power your Mac is using.")
        } details: {
            BatteryDetails(battery: battery, details: details, capacity: capacity, devices: devices)
        }
    }

    /// Connected devices that report a charge level.
    private var accessories: [(name: String, percent: Int)] {
        devices.filter(\.connected).compactMap { device in
            device.battery?.firstMatch(of: /(\d+)%/).flatMap { Int($0.1) }.map { (device.name, $0) }
        }.prefix(2).map { $0 }
    }

    private var footnote: String {
        let use = details?.systemWatts.map { String(localized: "Mac uses \(watts($0))") }
        let input = details?.inputWatts.map { String(localized: "\(watts($0)) from the charger") }
        let time = details?.minutesLeft.map(duration)
        var parts: [String] = []
        if battery.isFull || (battery.isPluggedIn && battery.percent == 100) {
            parts = [String(localized: "Full"), input ?? use].compactMap(\.self)
        } else if battery.isCharging {
            let into = details?.watts.flatMap { $0 >= 0.1 ? String(localized: "Charging at \(watts($0))") : nil } ?? String(localized: "Charging")
            parts = [into, time.map { String(localized: "full in \($0)") }].compactMap(\.self)
        } else if battery.isPluggedIn {
            parts = [String(localized: "Plugged in, not charging"), input ?? use].compactMap(\.self)
        } else {
            parts = [time.map { String(localized: "\($0) left") } ?? String(localized: "On battery"), use].compactMap(\.self)
        }
        return parts.joined(separator: " · ")
    }
}
