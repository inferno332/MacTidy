// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// One toggle per group of results: click to select the whole group, again to clear it.
/// Flat sharp 0 pt Editorial Broadsheet chips matching the zero-card grid.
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
                GroupChipButton(group: group) { toggle(group.id) }
            }
        }
    }
}

private struct GroupChipButton: View {
    let group: GroupChips.Group
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pageTint) private var pageTint

    var body: some View {
        let ink = Surface.ink(scheme)
        let paper = Surface.page(scheme)
        let muted = Surface.muted(scheme)
        let isOn = group.state == .all
        let isPartial = group.state == .some
        let border = (isOn || isPartial) ? pageTint : Surface.strongEdge(scheme).opacity(isHovered ? 0.65 : 0.36)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol(group.state))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isOn ? paper : (isPartial ? pageTint : muted))
                Text(group.title)
                    .font(.system(size: 11.5, weight: isOn ? .bold : .semibold))
                    .foregroundStyle(isOn ? paper : ink)
                Text(bytes(group.size))
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isOn ? paper.opacity(0.84) : muted)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background {
                ZStack {
                    if !isOn {
                        shape.fill(Surface.rim(scheme)).offset(y: 1)
                    }
                    shape.fill(
                        isOn ? pageTint
                        : (isHovered ? ink.opacity(0.06) : Surface.card(scheme))
                    )
                }
            }
            .overlay { shape.strokeBorder(border, lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(.pressable)
        .onHover { isHovered = $0 }
        .accessibilityValue(group.state == .all ? Text("Selected") : group.state == .some ? Text("Partly selected") : Text("Not selected"))
    }

    private func symbol(_ state: GroupSelection) -> String {
        switch state {
        case .none: "square"
        case .some: "minus.square.fill"
        case .all: "checkmark.square.fill"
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
