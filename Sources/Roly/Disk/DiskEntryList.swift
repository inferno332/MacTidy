// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// A list of items that can be picked with Command and Shift click.
struct DiskEntryList<Row: View>: View {
    let model: DiskModel
    let entries: [DiskReport.Entry]
    /// The same items under headings. Empty for a plain list.
    var sections: [Heading] = []
    /// The item under the pointer, here or in the map.
    var highlighted: String?
    /// The row to bring into view when the folder opens.
    let scrollTarget: String?
    @Binding var pending: DiskReport.Entry?
    @Binding var previewed: URL?
    @ViewBuilder let row: (DiskReport.Entry) -> Row
    /// The rows clicked or reached with the arrow keys. Some cannot be picked, because the Trash would refuse them.
    @State private var current: Set<String> = []

    struct Heading: Identifiable {
        let title: String
        let entries: [DiskReport.Entry]
        var id: String { title }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(get: { model.selection.paths }, set: { current = $0; model.select($0, among: entries) })) {
                if sections.isEmpty {
                    rows(entries)
                } else {
                    ForEach(sections) { section in Section(section.title) { rows(section.entries) } }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .task(id: scrollTarget) { if let scrollTarget { proxy.scrollTo(scrollTarget, anchor: .center) } }
        }
        .contextMenu(forSelectionType: String.self) { paths in
            if paths.count == 1, let entry = entry(in: paths) {
                DiskEntryMenu(entry: entry, isSelected: true, open: { model.open(entry) }, trash: { pending = entry },
                              preview: { previewed = URL(filePath: entry.path) }, toggle: { model.toggle(entry) })
            }
        } primaryAction: { paths in
            if let entry = entry(in: paths), entry.isDir { model.open(entry) }
        }
        .onKeyPress(.space) {
            let picked = entries.filter { model.selection.paths.contains($0.path) }
            guard picked.count == 1, !picked[0].isDir else { return .ignored }
            previewed = previewed == nil ? URL(filePath: picked[0].path) : nil
            return .handled
        }
    }

    private func rows(_ entries: [DiskReport.Entry]) -> some View { 
        ForEach(entries) { entry in
            let isPicked = model.selection.paths.contains(entry.path)
            row(entry)
                .selectionWash(isPicked || current.contains(entry.path) || highlighted == entry.path, color: isPicked ? .brand : .primary)
                .tag(entry.path)
        }
    }

    private func entry(in paths: Set<String>) -> DiskReport.Entry? { entries.first { paths.contains($0.path) } }
}
