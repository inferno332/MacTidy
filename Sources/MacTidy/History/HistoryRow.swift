// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct HistoryRow: View {
    let batch: HistoryBatch
    let isRestoring: Bool
    let isEmptied: Bool
    /// Nil restores everything in the batch.
    let restore: (TrashedItem?) -> Void

    var body: some View {
        DisclosureGroup {
            ForEach(batch.items) { item in
                HStack(spacing: 12) {
                    Text((item.original.path as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1).truncationMode(.middle).help(item.original.path)
                    Spacer()
                    Text(bytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
                    Group {
                        Button("Show in Trash", systemImage: "folder") {
                            NSWorkspace.shared.activateFileViewerSelecting([item.trashed])
                        }
                        .disabled(!item.isInTrash).help("Show in Trash")
                        Button("Copy Path", systemImage: "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(item.original.path, forType: .string)
                        }
                        .help("Copy Path")
                    }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
                    if !isEmptied, batch.items.count > 1 {
                        Button("Restore") { restore(item) }
                            .disabled(!item.isInTrash)
                            .accessibilityLabel("Restore \(item.original.lastPathComponent)")
                    }
                }
                .font(.callout)
            }
        } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "trash.fill", color: .gray, size: 32)
                VStack(alignment: .leading) {
                    Text(batch.title)
                    Text("\(batch.date, format: .dateTime.day().month().hour().minute()) · \(batch.items.count) items · \(bytes(batch.size))")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if isRestoring { ProgressView().controlSize(.small) }
                if isEmptied {
                    Text("No longer in the Trash").foregroundStyle(.secondary)
                } else {
                    Button("Restore", systemImage: "arrow.uturn.backward") { restore(nil) }
                }
            }
            .padding(.vertical, 4)
        }
    }
}
