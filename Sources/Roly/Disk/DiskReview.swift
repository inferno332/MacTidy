// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Lists what will move, so rows can be dropped before the final question.
struct DiskReview: View {
    let model: DiskModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let items = model.selection.toMove
        VStack(alignment: .leading, spacing: 12) {
            Text("Review \(items.count) items")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Surface.ink(scheme))
            List(items) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text(entry.name).foregroundStyle(Surface.ink(scheme)).lineLimit(1)
                        Text((entry.path as NSString).abbreviatingWithTildeInPath)
                            .font(.caption.monospaced())
                            .foregroundStyle(Surface.muted(scheme))
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Text(bytes(entry.size)).monospacedDigit().foregroundStyle(Surface.muted(scheme))
                    Button("Remove", systemImage: "minus.circle") { model.deselect([entry.path]) }
                        .labelStyle(.iconOnly)
                        .ledgerGhostButton(compact: true)
                        .help("Take this item out of the selection")
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            HStack {
                Text("\(bytes(model.selection.size)) in total").foregroundStyle(Surface.muted(scheme))
                Spacer()
                Button("Done") { dismiss() }
                    .ledgerPrimaryButton(compact: true)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .cottonSheetBackground()
        .quittableSheet()
        .frame(width: 520, height: 420)
        .onChange(of: items.isEmpty) { _, isEmpty in if isEmpty { dismiss() } }
    }
}
