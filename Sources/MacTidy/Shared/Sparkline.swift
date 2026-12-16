// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A small filled line. The newest sample sits at the right edge.
struct Sparkline: View {
    let values: [Double]
    let color: Color
    /// The top of the scale. Nil fits the highest value.
    var maximum: Double? = 100
    var capacity = LiveModel.historyLength

    var body: some View {
        Canvas { context, size in
            // The base line keeps the chart in place until enough samples arrive.
            var base = Path()
            base.move(to: CGPoint(x: 0, y: size.height - 0.5))
            base.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
            context.stroke(base, with: .color(color.opacity(0.3)), lineWidth: 1)
            guard values.count > 1 else { return }
            let top = max(maximum ?? (values.max() ?? 1), 0.001)
            let step = size.width / Double(capacity - 1)
            let start = size.width - Double(values.count - 1) * step
            let points = values.enumerated().map { index, value in
                CGPoint(x: start + Double(index) * step, y: 1 + (size.height - 2) * (1 - min(max(value, 0) / top, 1)))
            }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: start, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [color.opacity(0.35), color.opacity(0.02)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(color), style: .init(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        // One sample every two seconds.
        .help("The last \(capacity * 2) seconds")
        .accessibilityHidden(true)
    }
}
