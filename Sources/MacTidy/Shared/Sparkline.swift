// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A crisp stepped pixel sparkline with a 1-bit dithered fill beneath the line.
/// The newest sample sits at the right edge.
struct Sparkline: View {
    let values: [Double]
    let color: Color
    /// The top of the scale. Nil fits the highest value.
    var maximum: Double? = 100
    var capacity = LiveModel.historyLength

    var body: some View {
        Canvas { context, size in
            // Dotted baseline keeps the plot anchored until samples arrive.
            var base = Path()
            base.move(to: CGPoint(x: 0, y: size.height - 0.5))
            base.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
            context.stroke(base, with: .color(.primary.opacity(0.16)), style: .init(lineWidth: 1, dash: [2, 2]))
            guard values.count > 1 else { return }
            let top = max(maximum ?? (values.max() ?? 1), 0.001)
            let step = size.width / Double(capacity - 1)
            let start = size.width - Double(values.count - 1) * step
            let points = values.enumerated().map { index, value in
                CGPoint(x: start + Double(index) * step, y: 1 + (size.height - 2) * (1 - min(max(value, 0) / top, 1)))
            }

            // Stair-step path for crisp editorial/pixel telemetry aesthetic.
            var line = Path()
            line.move(to: points[0])
            for idx in 1..<points.count {
                line.addLine(to: CGPoint(x: points[idx].x, y: points[idx - 1].y))
                line.addLine(to: points[idx])
            }
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: start, y: size.height))
            area.closeSubpath()

            context.drawLayer { layer in
                layer.clip(to: area)
                let dot: CGFloat = 2
                let ditherColor = color.opacity(0.28)
                var x = (start / 4).rounded(.down) * 4
                while x < size.width {
                    var y: CGFloat = 0
                    var row = 0
                    while y < size.height {
                        let col = Int(x / dot)
                        if (row + col).isMultiple(of: 2) {
                            layer.fill(Path(CGRect(x: x, y: y, width: dot, height: dot)), with: .color(ditherColor))
                        }
                        y += dot
                        row += 1
                    }
                    x += dot
                }
            }
            context.stroke(line, with: .color(color), style: .init(lineWidth: 1.6, lineCap: .square, lineJoin: .miter))
        }
        // One sample every two seconds.
        .help("The last \(capacity * 2) seconds")
        .accessibilityHidden(true)
    }
}
