// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct Badge {
    let text: String
    var isWarning = false
}

/// One reading: what it is, the number, its shape over time, and one line of context.
struct Tile<Accessory: View, Chart: View>: View {
    let title: String
    let symbol: String
    let color: Color
    var badge: Badge?
    let number: String
    let unit: String
    let footnote: String
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let chart: Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: symbol).foregroundStyle(color).frame(width: 18)
                Text(title).fontWeight(.semibold).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if let badge { TileBadge(text: badge.text, isWarning: badge.isWarning) }
            }
            .font(.callout)
            .frame(height: 20)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(number).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                Text(unit).font(.callout.weight(.medium)).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                accessory
            }
            .padding(.top, 8)
            Spacer(minLength: 4)
            chart.frame(height: 34, alignment: .bottom)
            Text(footnote).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                .minimumScaleFactor(0.8).padding(.top, 10)
        }
        .lineLimit(1)
        .padding(14)
        .frame(height: 156)
        .cardBackground()
        .accessibilityElement(children: .combine)
    }
}

extension Tile where Accessory == EmptyView {
    init(title: String, symbol: String, color: Color, badge: Badge? = nil, number: String, unit: String,
         footnote: String, @ViewBuilder chart: () -> Chart) {
        self.init(title: title, symbol: symbol, color: color, badge: badge, number: number, unit: unit,
                  footnote: footnote, accessory: { EmptyView() }, chart: chart)
    }
}

struct TileBadge: View {
    let text: String
    var isWarning = false
    var body: some View {
        Text(text).font(.caption.weight(.medium)).monospacedDigit()
            .foregroundStyle(isWarning ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(isWarning ? AnyShapeStyle(.orange.opacity(0.35)) : AnyShapeStyle(.primary.opacity(0.07)),
                        in: .rect(cornerRadius: 6, style: .continuous))
    }
}

/// A row whose first tile is wider than the rest.
struct TileRow: Layout {
    var spacing: CGFloat = 12
    var lead: CGFloat = 1.35

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 900
        let widths = widths(for: width, count: subviews.count)
        let height = zip(subviews, widths).map { $0.sizeThatFits(.init(width: $1, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(for: bounds.width, count: subviews.count)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: width, height: bounds.height))
            x += width + spacing
        }
    }

    private func widths(for width: CGFloat, count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        let unit = max(width - spacing * CGFloat(count - 1), 0) / (lead + CGFloat(count - 1))
        return (0..<count).map { $0 == 0 ? unit * lead : unit }
    }
}
