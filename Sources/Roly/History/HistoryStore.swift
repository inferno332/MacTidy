// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore

@MainActor @Observable
final class HistoryStore {
    private(set) var batches: [HistoryBatch]
    private(set) var failures: [RemovalFailure] = []
    /// What the last restore put back, so the page can say so.
    private(set) var restored: [TrashedItem] = []
    private(set) var error: String?
    /// Everything moved so far, less what was put back.
    private(set) var total: MovedTotal
    private let totalStore = JSONStore<MovedTotal>(name: "moved-total.json")
    private let store = JSONStore<[HistoryBatch]>(name: "history.json")
    private let journal = RemovalJournal()
    @ObservationIgnored private var activeMoves = 0

    init() {
        let saved = store.loadOrSetAside() ?? []
        // Picks up files moved just before a crash or a forced quit.
        let recovered = HistoryBatch.withoutReplaced(journal.recover(into: saved))
        batches = recovered
        var total = totalStore.load() ?? MovedTotal(saved)
        let known = Set(saved.flatMap(\.items).map(\.id))
        total.add(recovered.flatMap(\.items).filter { !known.contains($0.id) })
        self.total = total
        if recovered != saved { save() }
    }

    func remove(
        _ requests: [RemovalRequest], title: String, openApp: @Sendable (RemovalRequest) -> String? = { _ in nil }
    ) async -> RemovalResult {
        var batch = HistoryBatch(title: title, items: [])
        activeMoves += 1
        let startup = StartupManager()
        let stopped = await startup.unload(before: requests)
        let result = await Trasher().move(requests, onMove: { [journal, batch] in journal.append($0, to: batch) }, openApp: openApp)
        await startup.reload(stopped, except: result.moved)
        activeMoves -= 1
        if !result.moved.isEmpty {
            batch.items = result.moved
            total.add(result.moved)
            batches = HistoryBatch.trimmed(HistoryBatch.withoutReplaced([batch] + batches))
            save()
        }
        return result
    }

    /// Restores the whole batch, or only the given item.
    func restore(_ batch: HistoryBatch, only item: TrashedItem? = nil) async {
        let outcome = await OperationGate.shared.run(String(localized: "Restore “\(batch.title)”")) {
            let outcome = await Trasher().restore(item.map { [$0] } ?? batch.items)
            // Its job was stopped when the launch file went to the Trash.
            await StartupManager().load(after: outcome.restored)
            return outcome
        }
        guard let outcome else { return }
        failures = outcome.failures
        restored = outcome.restored
        total.takeBack(outcome.restored)
        guard let index = batches.firstIndex(where: { $0.id == batch.id }) else { return }
        let restored = Set(outcome.restored.map(\.id))
        batches[index].items.removeAll { restored.contains($0.id) }
        if batches[index].items.isEmpty { batches.remove(at: index) }
        save()
    }

    func dismissRestore() {
        failures = []
        restored = []
    }

    /// Batches with nothing left to restore, because the Trash was emptied.
    private(set) var emptied: Set<HistoryBatch.ID> = []
    /// Batches that can be restored once their drive is connected again.
    private(set) var offline: Set<HistoryBatch.ID> = []
    func checkTrash() {
        let absent = batches.filter { !$0.items.contains(where: \.isInTrash) }
        offline = Set(absent.filter { $0.items.contains(where: \.isOnDisconnectedDisk) }.map(\.id))
        emptied = Set(absent.map(\.id)).subtracting(offline)
    }

    func forgetEmptied() {
        batches.removeAll { emptied.contains($0.id) }
        emptied = []
        save()
    }

    private func save() {
        do {
            try store.save(batches)
            try totalStore.save(total)
            error = nil
            // Another page may still be moving files that are only in the journal.
            if activeMoves == 0 { journal.clear() }
        } catch { self.error = String(localized: "Could not save the history: \(error.localizedDescription)") }
    }
}
