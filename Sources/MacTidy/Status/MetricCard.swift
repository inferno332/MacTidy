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
            HStack(spacing: 12) {
                RingGauge(value: percent / 100, color: isCritical ? .red : color, lineWidth: 6) {
                    Image(systemName: symbol).font(.title3).foregroundStyle(isCritical ? .red : color)
                }
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(title).foregroundStyle(.secondary)
                        if isCritical {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                                .accessibilityLabel(isLowBad ? "Running low" : "Almost full")
                        }
                    }
                    Text("\(Int(percent.rounded()))%")
                        .font(.system(.title2, design: .rounded, weight: .semibold)).monospacedDigit()
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }
}
