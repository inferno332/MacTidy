// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct CleanSection<Accessory: View>: View {
    let category: CleanCategory
    let items: [CleanItem]
    @Binding var selection: Set<CleanItem.ID>
    /// A search opens every group that has a match.
    let isSearching: Bool
    let openApps: OpenApps
    let quit: (OpenApp) -> Void
    let protect: (CleanItem) -> Void
    let preview: (URL) -> Void
    @ViewBuilder let accessory: Accessory
    @State private var isExpanded = false

    @ViewBuilder var body: some View {
        let isOpen = isExpanded || isSearching
        let free = items.filter { openApps.owner(of: $0) == nil }
        // A toggle needs at least one source; an unknown ID is never selected.
        let toggled = items.isEmpty ? [""] : (free.isEmpty ? items : free).map(\.id)
        CleanGroupHeader(title: category.title, note: category.note, symbol: category.symbol, color: category.color,
                         size: items.reduce(0) { $0 + $1.size }, count: countText, isOpen: isOpen) {
            isExpanded.toggle()
        } selector: {
            // Shows a dash when only part of the group is selected.
            Toggle(sources: toggled.map { $selection[contains: $0] }, isOn: \.self) {
                Text("Select all in \(category.title)")
            }
            .labelsHidden()
            .disabled(free.isEmpty)
            // The sessions group stays, empty, so its age can be changed.
            .opacity(items.isEmpty ? 0 : 1)
        } accessory: {
            CleanBadge(title: category.isRebuildable ? "Rebuilt automatically" : "Review first",
                       symbol: category.isRebuildable ? "checkmark.shield" : "eye",
                       color: category.isRebuildable ? .green : .orange)
            accessory
        }
        if isOpen {
            ForEach(items) { item in
                CleanRow(item: item, isSelected: $selection[contains: item.id], owner: openApps.owner(of: item), quit: quit,
                         protect: { protect(item) }, preview: preview)
                    .padding(.leading, 52)
            }
        }
    }

    private var countText: String {
        let selected = items.count { selection.contains($0.id) }
        return selected == 0 ? String(localized: "\(items.count) items") : String(localized: "\(selected) of \(items.count) selected")
    }
}
