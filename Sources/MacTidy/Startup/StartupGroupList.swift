// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Items grouped by app or vendor. A group with several files opens to show one row, and one switch, per file.
struct StartupGroupList: View {
    let items: [StartupItem]
    let model: StartupModel
    @Binding var pending: StartupItem?

    var body: some View {
        ForEach(StartupGroup.group(items)) { group in
            if group.items.count == 1 {
                row(group.items[0])
            } else {
                DisclosureGroup { ForEach(group.items, content: row) } label: { header(group) }
            }
        }
    }

    private func row(_ item: StartupItem) -> some View {
        StartupRow(item: item, isChanging: model.changing == item.id, isNew: model.newLabels.contains(item.label),
                   runtime: model.runtimes[item.id],
                   remove: item.canToggle && item.scope == .user ? { pending = item } : nil) { Task { await model.toggle(item) } }
    }

    private func header(_ group: StartupGroup) -> some View {
        HStack(spacing: 12) {
            AppIcon(url: group.items.lazy.compactMap(\.appURL).first, fallback: "gearshape.2")
            VStack(alignment: .leading) {
                Text(group.name).lineLimit(1)
                Text("\(group.items.count) items, \(group.items.count { $0.isEnabled }) on").font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
