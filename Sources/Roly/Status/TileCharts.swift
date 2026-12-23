// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct CoreBars: View {
    let cores: [DetailMetrics.Core]
    /// Of the tallest bar.
    var height: CGFloat = 34

    var body: some View {
        let ordered = cores.filter { !$0.isEfficiency } + cores.filter(\.isEfficiency)
        let hasKinds = cores.contains(where: \.isEfficiency)
        HStack(alignment: .bottom, spacing: 3) {
            // Stepped pixel LED columns: performance cores full cobalt, efficiency softer.
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, core in
                let maxSegments = 7
                let lit = max(1, Int((core.load / 100.0 * Double(maxSegments)).rounded()))
                VStack(spacing: 1.5) {
                    ForEach(0..<maxSegments, id: \.self) { row in
                        let fromBottom = maxSegments - 1 - row
                        let isOn = fromBottom < lit
                        Rectangle()
                            .fill(isOn
                                  ? Color.softBlue.opacity(core.isEfficiency ? 0.55 : 0.95)
                                  : Color.primary.opacity(0.08))
                            .frame(height: max(2.5, (height - CGFloat(maxSegments - 1) * 1.5) / CGFloat(maxSegments)))
                    }
                }
                .frame(maxWidth: .infinity)
                .help(name(of: core, hasKinds: hasKinds))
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

/// Stepped pixel progress bar with a subtle 1-bit Bayer dither checkerboard on the unfilled track.
struct FillBar: View {
    /// From 0 to 1.
    let value: Double
    let color: Color
    var height: CGFloat = 8
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let clamped = min(max(value, 0), 1)
        let trackOpacity = scheme == .dark ? 0.15 : 0.11
        Canvas { context, size in
            // Unfilled 1-bit checkerboard dither track
            let dotSize: CGFloat = 2
            let trackColor = Color.primary.opacity(trackOpacity)
            var x: CGFloat = 0
            var col = 0
            while x < size.width {
                var y: CGFloat = 0
                var row = 0
                while y < size.height {
                    if (row + col).isMultiple(of: 2) {
                        context.fill(Path(CGRect(x: x, y: y, width: dotSize, height: dotSize)), with: .color(trackColor))
                    }
                    y += dotSize
                    row += 1
                }
                x += dotSize
                col += 1
            }

            // Crisp stepped pixel fill blocks (4 pt block + 1.5 pt gap)
            let fillW = size.width * clamped
            let step: CGFloat = 5.5
            var bx: CGFloat = 0
            while bx < fillW {
                let bw = min(4.0, fillW - bx)
                if bw > 0.5 {
                    context.fill(Path(CGRect(x: bx, y: 0, width: bw, height: size.height)), with: .color(color))
                }
                bx += step
            }
            // Crisp hairline frame
            context.stroke(Path(CGRect(x: 0.5, y: 0.5, width: max(0, size.width - 1), height: max(0, size.height - 1))),
                           with: .color(Color.primary.opacity(0.16)), lineWidth: 1)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// How a reading moved over the last minute and a half.
struct TrendChart: View {
    @Environment(LiveModel.self) private var live
    let series: LiveModel.Series
    let color: Color
    /// Which reading it is, where the popover shows several.
    var title: String?
    /// The top of the scale. Without one the highest sample fills the chart.
    var full: Double?
    let format: (Double) -> String

    var body: some View {
        let values = live.history[series] ?? []
        if values.count > 1, let highest = values.max() {
            VStack(spacing: 4) {
                Sparkline(values: values, color: color, maximum: full).frame(height: 40)
                HStack {
                    if let title { Text(title).fontWeight(.semibold) }
                    Text("Last 90 seconds")
                    Spacer()
                    Text("Highest \(format(highest))").monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
