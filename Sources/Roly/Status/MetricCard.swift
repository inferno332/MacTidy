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
    @Environment(\.colorScheme) private var scheme

    private var isCritical: Bool { (isLowBad ? 100 - percent : percent) >= 85 }

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let fill = isCritical ? warn : color

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Circle()
                    .fill(fill)
                    .frame(width: 5.5, height: 5.5)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.5)
                    .foregroundStyle(muted)
                Spacer(minLength: 4)
                if isCritical {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9.5))
                        .foregroundStyle(warn)
                        .accessibilityLabel(isLowBad ? "Running low" : "Almost full")
                }
                Text("\(Int(percent.rounded()))%")
                    .font(.system(size: 16, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(isCritical ? warn : ink)
            }
            FillBar(value: percent / 100, color: fill, height: 5)
                .clipShape(RoundedRectangle(cornerRadius: 2.5, style: .continuous))
            Text(detail)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(muted)
        }
        .lineLimit(1)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .top) {
            if isCritical { Rectangle().fill(warn).frame(height: 2) }
        }
        .accessibilityElement(children: .combine)
    }
}
