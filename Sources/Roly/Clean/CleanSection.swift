// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct CleanSection<Accessory: View>: View {
    let category: CleanCategory
    let items: [CleanItem]
    @Binding var selection: Set<CleanItem.ID>
    /// The row the keyboard is on. Not the same as a ticked one.
    let focusedID: CleanItem.ID?
    /// The object that stands for this group is under the pointer in the scene.
    let isHighlighted: Bool
    @Binding var isExpanded: Bool
    let hover: (Bool) -> Void
    /// A search opens every group that has a match.
    let isSearching: Bool
    let openApps: OpenApps
    let quit: (OpenApp) -> Void
    let protect: (CleanItem) -> Void
    let preview: (URL) -> Void
    @ViewBuilder let accessory: Accessory

    init(
        category: CleanCategory,
        items: [CleanItem],
        selection: Binding<Set<CleanItem.ID>>,
        focusedID: CleanItem.ID?,
        isHighlighted: Bool,
        isExpanded: Binding<Bool>,
        hover: @escaping (Bool) -> Void,
        isSearching: Bool,
        openApps: OpenApps,
        quit: @escaping (OpenApp) -> Void,
        protect: @escaping (CleanItem) -> Void,
        preview: @escaping (URL) -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.category = category
        self.items = items
        self._selection = selection
        self.focusedID = focusedID
        self.isHighlighted = isHighlighted
        self._isExpanded = isExpanded
        self.hover = hover
        self.isSearching = isSearching
        self.openApps = openApps
        self.quit = quit
        self.protect = protect
        self.preview = preview
        self.accessory = accessory()
    }

    @ViewBuilder var body: some View {
        let isOpen = isExpanded || isSearching
        let free = items.filter { openApps.owner(of: $0) == nil }
        let freeIDs = free.map(\.id)
        CleanGroupHeader(title: category.title, note: category.note, symbol: category.symbol, color: category.color,
                         size: items.reduce(0) { $0 + $1.size }, count: countText, isOpen: isOpen) {
            isExpanded.toggle()
        } selector: {
            // Shows a dash when only part of the group is selected.
            LedgerCheckbox(
                state: GroupSelection(of: freeIDs, in: selection),
                label: String(localized: "Select all in \(category.title)")
            ) {
                selection = GroupSelection.toggling(freeIDs, in: selection)
            }
            .disabled(free.isEmpty)
            // The sessions group stays, empty, so its age can be changed.
            .opacity(items.isEmpty ? 0 : 1)
        } accessory: {
            CleanBadge(title: category.isRebuildable ? "Rebuilt automatically" : "Review first",
                       symbol: category.isRebuildable ? "checkmark.shield" : "eye")
            accessory
        }
        .onHover(perform: hover)
        .selectionWash(isHighlighted)
        .id(category)
        if isOpen {
            ForEach(items) { item in
                CleanRow(item: item, isSelected: $selection[contains: item.id], owner: openApps.owner(of: item), quit: quit,
                         protect: { protect(item) }, preview: preview)
                    .padding(.leading, 52)
                    .selectionWash(item.id == focusedID, color: .primary)
            }
        }
    }

    private var countText: String {
        let selected = items.count { selection.contains($0.id) }
        return selected == 0 ? String(localized: "\(items.count) items") : String(localized: "\(selected) of \(items.count) selected")
    }
}
