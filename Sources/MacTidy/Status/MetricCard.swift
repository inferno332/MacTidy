// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct MetricCard: View {
    let title: String
    let symbol: String
    let color: Color
    let percent: Double
    let detail: String
    /// A nearly empty battery is the problem, not a full one.
    var isLowBad = false

    private var isCritical: Bool { (isLowBad ? 100 - percent : percent) >= 90 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Label { Text(title).foregroundStyle(.secondary) } icon: { Image(systemName: symbol).foregroundStyle(color) }
                Spacer(minLength: 4)
                if isCritical {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        .accessibilityLabel(isLowBad ? "Running low" : "Almost full")
                }
                Text("\(Int(percent.rounded()))%").fontWeight(.semibold).monospacedDigit()
            }
            FillBar(value: percent / 100, color: isCritical ? .orange : color, height: 4)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .padding(12)
        .cardBackground()
        .accessibilityElement(children: .combine)
    }
}
