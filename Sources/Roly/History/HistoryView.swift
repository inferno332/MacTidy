// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @State private var restoring: UUID?
    @State private var query = ""

    private var days: [HistoryDay] { HistoryBatch.days(of: history.batches.filter { $0.matches(query) }) }

    var body: some View {
        VStack(spacing: 0) {
            LedgerPageStrip(
                icon: .ledger,
                title: String(localized: "History"),
                subtitle: history.batches.isEmpty ? nil : String(localized: "\(history.batches.count) moves · \(bytes(history.batches.reduce(0) { $0 + $1.size }))")
            ) {
                HStack(spacing: 8) {
                    if !history.batches.isEmpty {
                        LedgerSearchField(text: $query, prompt: String(localized: "Search by path"), width: 220)
                    }
                    if !history.emptied.isEmpty {
                        Button("Clear Unavailable", systemImage: "text.badge.minus", action: history.forgetEmptied)
                            .ledgerButton()
                            .help("Remove entries whose files are no longer in the Trash")
                    }
                }
            }

            if let error = history.error { ErrorBanner(message: error).padding([.horizontal, .top], 20) }
            if !history.restored.isEmpty || !history.failures.isEmpty {
                RestoreSummary(restored: history.restored, failures: history.failures, dismiss: history.dismissRestore)
                    .padding([.horizontal, .top], 20)
            }

            if history.batches.isEmpty {
                PageStart(page: .history, title: String(localized: "Nothing here yet"),
                          message: String(localized: "Anything Roly moves to the Trash appears here so you can restore it.")) { EmptyView() }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(days) { day in
                            LedgerSectionHeader(
                                title: day.day.formatted(.dateTime.weekday(.wide).day().month().year()),
                                detail: "\(day.batches.count)",
                                horizontalPadding: 24
                            )
                            ForEach(day.batches) { batch in
                                HistoryRow(
                                    batch: batch,
                                    isRestoring: restoring == batch.id,
                                    isEmptied: history.emptied.contains(batch.id)
                                ) { restore(batch, only: $0) }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .disabled(restoring != nil)
                .overlay { if days.isEmpty { ContentUnavailableView.search(text: query) } }

                HStack {
                    Text("Items stay recoverable here until you empty the macOS Trash.")
                    Spacer()
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.primary.opacity(0.12)).frame(height: 1)
                }
            }
        }
        .onAppear(perform: history.checkTrash)
        .onDisappear(perform: history.dismissRestore)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in history.checkTrash() }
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
