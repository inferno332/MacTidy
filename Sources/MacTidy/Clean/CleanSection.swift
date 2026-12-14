// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct CleanSection: View {
    let category: CleanCategory
    let items: [CleanItem]
    @Binding var selection: Set<CleanItem.ID>
    /// A search opens every group that has a match.
    let isSearching: Bool
    let protect: (CleanItem) -> Void
    let preview: (URL) -> Void
    @State private var isExpanded = false

    @ViewBuilder var body: some View {
        let isOpen = isExpanded || isSearching
        HStack(spacing: 12) {
            Image(systemName: "chevron.right").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: 12)
                .accessibilityHidden(true)
            // Shows a dash when only part of the group is selected.
            Toggle(sources: items.map { $selection[contains: $0.id] }, isOn: \.self) {
                Text("Select all in \(category.title)")
            }
            .labelsHidden()
            IconTile(symbol: category.symbol, color: category.color, size: 36)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            VStack(alignment: .leading) {
                HStack(spacing: 8) {
                    Text(category.title).font(.headline)
                    Label(category.isRebuildable ? "Rebuilt automatically" : "Review first",
                          systemImage: category.isRebuildable ? "checkmark.shield" : "eye")
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .symbolRenderingMode(.monochrome)
                        .labelStyle(BadgeLabelStyle())
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background((category.isRebuildable ? Color.green : .orange).opacity(0.18), in: .capsule)
                }
                Text(category.note).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(bytes(items.reduce(0) { $0 + $1.size }))
                Text(countText).font(.callout).foregroundStyle(.secondary)
            }
            .monospacedDigit()
        }
        .padding(.vertical, 8)
        .contentShape(.rect)
        // The whole row opens the group; the checkbox keeps its own click.
        .onTapGesture { withAnimation(.snappy(duration: 0.2)) { isExpanded.toggle() } }
        .accessibilityAction(named: isOpen ? Text("Collapse") : Text("Expand")) { isExpanded.toggle() }
        if isOpen {
            ForEach(items) { item in
                CleanRow(item: item, isSelected: $selection[contains: item.id], protect: { protect(item) }, preview: preview)
                    .padding(.leading, 52)
            }
        }
    }

    private var countText: String {
        let selected = items.count { selection.contains($0.id) }
        return selected == 0 ? String(localized: "\(items.count) items") : String(localized: "\(selected) of \(items.count) selected")
    }
}

/// List rows tint label icons with the accent colour; a badge keeps its text colour.
private struct BadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(.primary)
            configuration.title
        }
    }
}
