// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Items grouped by app or vendor. A group with several files opens to show one row, and one switch, per file.
struct StartupGroupList: View {
    let items: [StartupItem]
    let model: StartupModel
    @Binding var pending: StartupItem?
    @State private var expanded: Set<StartupGroup.ID> = []

    var body: some View {
        let grouped = StartupGroup.group(items)
        let hasExpandable = grouped.contains { $0.items.count > 1 }
        ForEach(grouped) { group in
            if group.items.count == 1 {
                row(group.items[0], indented: false, reserveChevron: hasExpandable)
            } else {
                let isOpen = expanded.contains(group.id)
                StartupGroupHeaderRow(group: group, isOpen: isOpen) {
                    withMotion(Motion.settle) {
                        if isOpen { expanded.remove(group.id) } else { expanded.insert(group.id) }
                    }
                }
                if isOpen {
                    ForEach(group.items) { item in
                        row(item, indented: true, reserveChevron: false).transition(.unfold)
                    }
                }
            }
        }
    }

    private func row(_ item: StartupItem, indented: Bool, reserveChevron: Bool) -> some View {
        StartupRow(
            item: item,
            isChanging: model.changing == item.id,
            isNew: model.newLabels.contains(item.label),
            runtime: model.runtimes[item.id],
            indented: indented,
            reserveChevron: reserveChevron,
            remove: item.isRemovable ? { pending = item } : nil
        ) { Task { await model.toggle(item) } }
    }
}

private struct StartupGroupHeaderRow: View {
    let group: StartupGroup
    let isOpen: Bool
    let toggle: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(muted)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .frame(width: 12)
                AppIcon(url: group.items.lazy.compactMap(\.appURL).first, fallback: "gearshape.2", size: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    Text("\(group.items.count) items, \(group.items.count { $0.isEnabled }) on")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(isHovered ? ink.opacity(0.035) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
