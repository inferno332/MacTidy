// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct LeftoverSection: View {
    let title: String
    let note: String?
    let items: [Leftover]
    @Binding var selection: Set<Leftover.ID>

    var body: some View {
        if !items.isEmpty {
            Section(title) {
                if let note { Text(note).font(.callout).foregroundStyle(.secondary) }
                ForEach(items) { LeftoverRow(item: $0, selection: $selection) }
            }
        }
    }
}

struct LeftoverRow: View {
    let item: Leftover
    @Binding var selection: Set<Leftover.ID>

    var body: some View {
        Toggle(isOn: $selection[contains: item.id]) {
            HStack {
                Text((item.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(bytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .help(item.path)
    }
}
