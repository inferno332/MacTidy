// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The row that names a group and opens it.
struct CleanGroupHeader<Selector: View, Accessory: View>: View {
    let title: String
    let note: String
    let symbol: String
    let color: Color
    let size: Int64
    let count: String
    let isOpen: Bool
    let toggle: () -> Void
    @ViewBuilder let selector: Selector
    /// Follows the title: badges and small menus.
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "chevron.right").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: 12)
                .accessibilityHidden(true)
            selector
            IconTile(symbol: symbol, color: color, size: 36)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            VStack(alignment: .leading) {
                HStack(spacing: 8) {
                    Text(title).font(.headline)
                    accessory
                }
                Text(note).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(bytes(size))
                Text(count).font(.callout).foregroundStyle(.secondary)
            }
            .monospacedDigit()
        }
        .padding(.vertical, 8)
        .contentShape(.rect)
        // The whole row opens the group; the checkbox keeps its own click.
        .onTapGesture { withAnimation(.snappy(duration: 0.2)) { toggle() } }
        .accessibilityAction(named: isOpen ? Text("Collapse") : Text("Expand")) { toggle() }
    }
}
