// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// A list of items that can be picked with Command and Shift click.
struct DiskEntryList<Row: View>: View {
    let model: DiskModel
    let entries: [DiskReport.Entry]
    /// The row to bring into view when the folder opens.
    let scrollTarget: String?
    @Binding var pending: DiskReport.Entry?
    @Binding var previewed: URL?
    @ViewBuilder let row: (DiskReport.Entry) -> Row

    var body: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(get: { model.selection.paths }, set: { model.select($0, among: entries) })) {
                ForEach(entries) { row($0).tag($0.path) }
            }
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

    private func entry(in paths: Set<String>) -> DiskReport.Entry? { entries.first { paths.contains($0.path) } }
}
