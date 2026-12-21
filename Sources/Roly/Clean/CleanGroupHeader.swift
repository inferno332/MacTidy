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
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(muted)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: 12)
                .accessibilityHidden(true)
            selector
            RowSymbol(name: symbol, color: color)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(ink)
                    accessory
                }
                Text(note)
                    .font(.callout)
                    .foregroundStyle(muted)
                    .lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text(bytes(size))
                    .foregroundStyle(ink)
                Text(count)
                    .font(.callout)
                    .foregroundStyle(muted)
            }
            .monospacedDigit()
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(isHovered ? ink.opacity(0.035) : Color.clear, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        // The whole row opens the group; the checkbox keeps its own click.
        .onTapGesture { withMotion(Motion.settle) { toggle() } }
        .accessibilityAction(named: isOpen ? Text("Collapse") : Text("Expand")) { toggle() }
    }
}
