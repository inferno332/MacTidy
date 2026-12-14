// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class HistoryStore {
    private(set) var batches: [HistoryBatch]
    private(set) var failures: [RemovalFailure] = []
    private(set) var error: String?
    private let store = JSONStore<[HistoryBatch]>(name: "history.json")
    private let journal = RemovalJournal()
    @ObservationIgnored private var activeMoves = 0

    init() {
        let saved = store.loadOrSetAside() ?? []
        // Picks up files moved just before a crash or a forced quit.
        batches = journal.recover(into: saved)
        if batches != saved { save() }
    }

    func remove(_ requests: [RemovalRequest], title: String) async -> RemovalResult {
        var batch = HistoryBatch(title: title, items: [])
        activeMoves += 1
        let result = await Trasher().move(requests) { [journal, batch] in journal.append($0, to: batch) }
        activeMoves -= 1
        if !result.moved.isEmpty {
            batch.items = result.moved
            batches = HistoryBatch.trimmed([batch] + batches)
            save()
        }
        return result
    }

    /// Restores the whole batch, or only the given item.
    func restore(_ batch: HistoryBatch, only item: TrashedItem? = nil) async {
        let outcome = await Trasher().restore(item.map { [$0] } ?? batch.items)
        failures = outcome.failures
        guard let index = batches.firstIndex(where: { $0.id == batch.id }) else { return }
        let restored = Set(outcome.restored.map(\.id))
        batches[index].items.removeAll { restored.contains($0.id) }
        if batches[index].items.isEmpty { batches.remove(at: index) }
        save()
    }

    func dismissFailures() { failures = [] }

    /// Batches with nothing left to restore, because the Trash was emptied.
    private(set) var emptied: Set<HistoryBatch.ID> = []
    func checkTrash() { emptied = Set(batches.filter { !$0.items.contains(where: \.isInTrash) }.map(\.id)) }

    func forgetEmptied() {
        batches.removeAll { emptied.contains($0.id) }
        emptied = []
        save()
    }

    private func save() {
        do {
            try store.save(batches)
            error = nil
            // Another page may still be moving files that are only in the journal.
            if activeMoves == 0 { journal.clear() }
        } catch { self.error = String(localized: "Could not save the history: \(error.localizedDescription)") }
    }
}
