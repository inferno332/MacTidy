// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct LeftoverSection: View {
    let title: String
    let note: String?
    let items: [Leftover]
    @Binding var selection: Set<Leftover.ID>

    var body: some View {
        // Data that may be hard to replace always needs its own tick.
        let usual = Set(items.filter { $0.caution == nil }.map(\.id))
        if !items.isEmpty {
            Section {
                if let note { Text(note).font(.callout).foregroundStyle(.secondary) }
                ForEach(items) { LeftoverRow(item: $0, selection: $selection) }
            } header: {
                HStack {
                    Text(title)
                    Spacer()
                    Button("Select All") { selection.formUnion(usual) }
                        .disabled(usual.isSubset(of: selection))
                        .help("Items with a warning are left for you to select one by one")
                    Button("Select None") { selection.subtract(items.map(\.id)) }
                        .disabled(selection.isDisjoint(with: items.map(\.id)))
                }
                .buttonStyle(.borderless).controlSize(.small)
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
                VStack(alignment: .leading) {
                    Text((item.path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1).truncationMode(.middle)
                    Text(item.summary).font(.caption).foregroundStyle(.secondary)
                    if let caution = item.caution {
                        Label(caution.reason, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(bytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .help(item.path)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: item.path)]) }
        }
    }
}
