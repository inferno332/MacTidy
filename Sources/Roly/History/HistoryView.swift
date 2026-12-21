// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct HistoryView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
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
                historyEmptyHero
            } else {
                HistoryArchiveScene(
                    batches: archiveItems,
                    isRestoring: restoring != nil
                ) { batchTitle in
                    query = query.caseInsensitiveCompare(batchTitle) == .orderedSame ? "" : batchTitle
                }
                .frame(height: 142)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
                }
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
                .foregroundStyle(Surface.muted(scheme))
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .overlay(alignment: .top) {
                    Rectangle().fill(Surface.edge(scheme)).frame(height: 1)
                }
            }
        }
        .onAppear(perform: history.checkTrash)
        .onDisappear(perform: history.dismissRestore)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in history.checkTrash() }
    }

    private var archiveItems: [SceneItem] {
        let recent = Array(history.batches.prefix(4))
        let largest = max(recent.map(\.size).max() ?? 1, 1)
        return recent.map { batch in
            SceneItem(
                id: batch.title,
                title: batch.title,
                detail: bytes(batch.size),
                weight: Double(batch.size) / Double(largest),
                selected: query.caseInsensitiveCompare(batch.title) == .orderedSame ? 1 : 0
            )
        }
    }

    private var historyEmptyHero: some View {
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let strongRule = Surface.strongEdge(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                HistoryArchiveScene(
                    batches: [],
                    isRestoring: false,
                    reserve: 452,
                    paperOverride: paper
                )

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        PixelBadgeView(icon: .ledger)
                            .frame(width: 15, height: 15)
                        Text(String(localized: "History").uppercased())
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(muted)
                    }
                    Text("Nothing here yet")
                        .font(.system(size: 28, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(ink)
                        .padding(.top, 12)
                    Text("Anything Roly moves to the Trash appears here so you can restore it.")
                        .font(.system(size: 13))
                        .foregroundStyle(muted)
                        .frame(maxWidth: 380, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
                .frame(width: 400, alignment: .leading)
                .padding(.leading, 28)
                .padding(.top, 26)
                .padding(.bottom, 22)
            }
            .frame(height: 212)
            .overlay(alignment: .bottom) {
                Rectangle().fill(strongRule).frame(height: 1.5)
            }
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
