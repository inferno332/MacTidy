// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @State private var restoring: UUID?
    @State private var query = ""

    private var days: [HistoryDay] { HistoryBatch.days(of: history.batches.filter { $0.matches(query) }) }

    var body: some View {
        VStack(spacing: 0) {
            if let error = history.error { ErrorBanner(message: error).padding(20) }
            if !history.restored.isEmpty || !history.failures.isEmpty {
                RestoreSummary(restored: history.restored, failures: history.failures, dismiss: history.dismissRestore).padding(20)
            }
            if history.batches.isEmpty {
                PageStart(page: .history, title: String(localized: "Nothing here yet"),
                          message: String(localized: "Anything MacTidy moves to the Trash appears here so you can restore it.")) { EmptyView() }
            } else {
                Baskets(batches: history.batches)
                List {
                    ForEach(days) { day in
                        Section(day.day.formatted(.dateTime.weekday(.wide).day().month().year())) {
                            ForEach(day.batches) { batch in
                                HistoryRow(batch: batch, isRestoring: restoring == batch.id, isEmptied: history.emptied.contains(batch.id)) { restore(batch, only: $0) }
                            }
                        }
                    }
                }
                .disabled(restoring != nil)
                .overlay { if days.isEmpty { ContentUnavailableView.search(text: query) } }
                .searchable(text: $query, prompt: "Search by path")
            }
        }
        .toolbar {
            if !history.emptied.isEmpty {
                Button("Remove Emptied", systemImage: "text.badge.minus", action: history.forgetEmptied)
                    .help("Remove entries whose files are no longer in the Trash")
            }
        }
        .onAppear(perform: history.checkTrash)
        .onDisappear(perform: history.dismissRestore)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in history.checkTrash() }
        .navigationSubtitle(history.batches.isEmpty ? "" : "\(history.batches.count) moves · \(bytes(history.batches.reduce(0) { $0 + $1.size }))")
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
