// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Stands in for the battery tile on a Mac without a battery.
struct AccessoriesTile: View {
    let accessories: [Accessory]
    let model: AccessoriesModel

    var body: some View {
        TileButton(title: String(localized: "Accessories")) {
            Tile(title: String(localized: "Accessories"), symbol: "headphones", color: .softGreen,
                 number: accessories.isEmpty ? "–" : "\(accessories.count)", unit: String(localized: "connected"),
                 footnote: footnote) {
                HStack(spacing: 6) {
                    ForEach(accessories) { device in AccessoryRing(device: device) }
                    Spacer(minLength: 0)
                }
            }
        } details: {
            if accessories.isEmpty { Text("No connected accessory reports its charge.").foregroundStyle(.secondary) }
            ForEach(accessories) { DetailRow(name: $0.name, value: "\($0.percent)%") }
            Divider()
            HStack {
                if let checked = model.checked {
                    Text("Checked \(checked.formatted(date: .omitted, time: .shortened))").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Check Again", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                    .disabled(model.isReading)
            }
            .font(.callout)
        }
    }

    private var footnote: String {
        guard let lowest = accessories.min(by: { $0.percent < $1.percent }) else { return String(localized: "No charge levels") }
        return String(localized: "Lowest: \(lowest.name) \(lowest.percent)%")
    }
}

struct AccessoryRing: View {
    let device: Accessory

    var body: some View {
        RingGauge(value: Double(device.percent) / 100, color: device.percent <= 10 ? .orange : .softGreen, lineWidth: 3) {
            Image(systemName: DeviceSymbol.name(for: device.name)).font(.caption2)
        }
        .frame(width: 28, height: 28)
        .help("\(device.name): \(device.percent)%")
        .accessibilityElement()
        .accessibilityLabel("\(device.name): \(device.percent)%")
    }
}
