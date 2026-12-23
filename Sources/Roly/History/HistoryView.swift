// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    @State private var restoring: UUID?
    @State private var query = ""
    @AppStorage("historySheetExpanded") private var isTableExpanded = true

    private var days: [HistoryDay] { HistoryBatch.days(of: history.batches.filter { $0.matches(query) }) }

    var body: some View {
        SlidingCottonSheet(mode: (!history.batches.isEmpty && isTableExpanded) ? .expandedTable : .split) {
            VStack(spacing: 0) {
                LedgerPageStrip(
                    icon: .ledger,
                    title: String(localized: "History"),
                    subtitle: history.batches.isEmpty ? nil : String(localized: "\(history.batches.count) moves · \(bytes(history.batches.reduce(0) { $0 + $1.size }))")
                ) {
                    HStack(spacing: 6) {
                        if !history.batches.isEmpty {
                            LedgerSearchField(text: $query, prompt: String(localized: "Search by path"), width: isTableExpanded ? 210 : 148)
                        }
                        if !history.emptied.isEmpty && isTableExpanded {
                            Button("Clear Unavailable", systemImage: "text.badge.minus", action: history.forgetEmptied)
                                .ledgerButton()
                                .help("Remove entries whose files are no longer in the Trash")
                        }
                        if !history.batches.isEmpty {
                            CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                        }
                    }
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                }

                if let error = history.error { ErrorBanner(message: error).padding([.horizontal, .top], 20) }
                if !history.restored.isEmpty || !history.failures.isEmpty {
                    RestoreSummary(restored: history.restored, failures: history.failures, dismiss: history.dismissRestore)
                        .padding([.horizontal, .top], 20)
                        .transition(.rise)
                }

                if history.batches.isEmpty {
                    historyEmptyHero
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
                        if !history.emptied.isEmpty && !isTableExpanded {
                            Button("Clear Unavailable", action: history.forgetEmptied)
                                .ledgerGhostButton(compact: true)
                                .help("Remove entries whose files are no longer in the Trash")
                        }
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Surface.muted(scheme))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .overlay(alignment: .top) {
                        Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                    }
                }
            }
            .motion(Motion.settle, value: history.restored.isEmpty && history.failures.isEmpty)
        } wideStage: {
            CottonHistoryStage(isRestoring: restoring != nil || !history.restored.isEmpty)
        }
        .onAppear(perform: history.checkTrash)
        .onDisappear(perform: history.dismissRestore)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in history.checkTrash() }
    }

    private var historyEmptyHero: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(String(localized: "History").uppercased())
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(Page.history.accent(scheme))
                Text("Nothing here yet")
                    .font(.system(size: 32, weight: .heavy))
                    .tracking(-0.9)
                    .foregroundStyle(ink)
                    .padding(.top, 10)
                Text("Anything Roly moves to the Trash appears here so you can restore it.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 28)
            .padding(.top, 26)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
