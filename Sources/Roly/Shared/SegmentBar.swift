// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// One bar split by share, with a legend that repeats the numbers as text.
struct SegmentBar: View {
    struct Segment: Identifiable {
        let name: String
        let value: Int64
        let color: Color
        var id: String { name }
    }
    let segments: [Segment]
    var format: (Int64) -> String = bytes
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shown = segments.filter { $0.value > 0 }
        let total = Double(max(shown.reduce(0) { $0 + $1.value }, 1))
        let barShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)
        let swatchShape = RoundedRectangle(cornerRadius: 2.5, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { area in
                let room = max(area.size.width - CGFloat(max(shown.count - 1, 0)) * 2, 0)
                HStack(spacing: 2) {
                    ForEach(shown) { segment in
                        Rectangle().fill(segment.color)
                            .frame(width: room * Double(segment.value) / total)
                            .help("\(segment.name): \(format(segment.value))")
                    }
                }
            }
            .frame(height: 10)
            .clipShape(barShape)
            .overlay(barShape.strokeBorder(Surface.strongEdge(scheme).opacity(0.28), lineWidth: 1))
            .accessibilityHidden(true)
            FlowLayout(spacing: 16) {
                ForEach(shown) { segment in
                    HStack(spacing: 6) {
                        swatchShape.fill(segment.color).frame(width: 8, height: 8)
                        Text(segment.name).foregroundStyle(Surface.muted(scheme))
                        Text(format(segment.value)).foregroundStyle(Surface.ink(scheme)).monospacedDigit()
                    }
                    .font(.callout)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Places children in rows and wraps to the next line.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, point) in zip(subviews, arrange(subviews, width: bounds.width).points) {
            subview.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { (x, y, rowHeight) = (0, y + rowHeight + 6, 0) }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return (points, widest, y + rowHeight)
    }
}
