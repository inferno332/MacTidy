// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Lists what will move, so rows can be dropped before the final question.
struct DiskReview: View {
    let model: DiskModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let items = model.selection.toMove
        VStack(alignment: .leading, spacing: 12) {
            Text("Review \(items.count) items").font(.title3.weight(.semibold))
            List(items) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text(entry.name).lineLimit(1)
                        Text((entry.path as NSString).abbreviatingWithTildeInPath).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Text(bytes(entry.size)).monospacedDigit().foregroundStyle(.secondary)
                    Button("Remove", systemImage: "minus.circle") { model.deselect([entry.path]) }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Take this item out of the selection")
                }
            }
            HStack {
                Text("\(bytes(model.selection.size)) in total").foregroundStyle(.secondary)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520, height: 420)
        .onChange(of: items.isEmpty) { _, isEmpty in if isEmpty { dismiss() } }
    }
}
