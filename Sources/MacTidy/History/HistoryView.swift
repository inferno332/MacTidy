// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @State private var restoring: UUID?

    var body: some View {
        VStack(spacing: 0) {
            if let error = history.error { ErrorBanner(message: error).padding(20) }
            if !history.failures.isEmpty {
                ErrorBanner(message: String(localized: "\(history.failures.count) items could not be restored. \(history.failures[0].reason)")).padding(20)
            }
            if history.batches.isEmpty {
                PageStart(page: .history, title: String(localized: "Nothing here yet"),
                          message: String(localized: "Anything MacTidy moves to the Trash appears here so you can restore it.")) { EmptyView() }
            } else {
                List(history.batches) { batch in
                    HistoryRow(batch: batch, isRestoring: restoring == batch.id, isEmptied: history.emptied.contains(batch.id)) { restore(batch, only: $0) }
                }
                .disabled(restoring != nil)
            }
        }
        .toolbar {
            if !history.emptied.isEmpty {
                Button("Remove Emptied", systemImage: "text.badge.minus", action: history.forgetEmptied)
                    .help("Remove entries whose files are no longer in the Trash")
            }
        }
        .onAppear(perform: history.checkTrash)
        .onDisappear(perform: history.dismissFailures)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in history.checkTrash() }
        .navigationSubtitle("\(history.batches.count) moves")
    }

    private func restore(_ batch: HistoryBatch, only item: TrashedItem?) {
        restoring = batch.id
        Task {
            await history.restore(batch, only: item)
            history.checkTrash()
            restoring = nil
        }
    }
}
