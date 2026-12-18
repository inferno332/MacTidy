// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// One toggle per group of results: click to select the whole group, again to clear it.
/// It shows how much of the group is selected and how large it is.
struct GroupChips: View {
    struct Group: Identifiable, Equatable {
        let id: String
        let title: String
        let size: Int64
        let state: GroupSelection
    }

    let groups: [Group]
    let toggle: (Group.ID) -> Void

    var body: some View {
        // Wraps onto more lines when the window is narrow.
        ChipFlow(spacing: 6) {
            ForEach(groups) { group in
                Button { toggle(group.id) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: symbol(group.state))
                            .foregroundStyle(group.state == .none ? Color.secondary : Color.brand)
                        Text(group.title)
                        Text(bytes(group.size)).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .font(.callout)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityValue(group.state == .all ? Text("Selected") : group.state == .some ? Text("Partly selected") : Text("Not selected"))
            }
        }
    }

    private func symbol(_ state: GroupSelection) -> String {
        switch state {
        case .none: "circle"
        case .some: "minus.circle.fill"
        case .all: "checkmark.circle.fill"
        }
    }
}

/// Lays out views in rows, wrapping to the next row when one is full.
struct ChipFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func rows(width: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width { rows.append(Row()) }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
