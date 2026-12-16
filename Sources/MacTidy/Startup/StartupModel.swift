// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class StartupModel {
    private(set) var items: [StartupItem] = []
    private(set) var isLoading = false
    private(set) var changing: StartupItem.ID?
    /// Filled in after the list, because each job takes its own question to launchd.
    private(set) var runtimes: [StartupItem.ID: StartupRuntime] = [:]
    private(set) var error: String?
    /// Items added since the user last opened the Startup Items page.
    private(set) var newLabels: Set<String> = []
    private let manager = StartupManager()
    private let memory = StartupMemory()

    func load() async {
        isLoading = true
        items = await manager.items()
        // Badges stay until the page closes, although its items are already seen.
        newLabels = newLabels.intersection(items.map(\.label)).union(memory.newLabels(in: items))
        isLoading = false
        runtimes = await manager.runtimes(of: items)
    }

    /// For the Startup Items page: what it lists counts as seen.
    func show() async {
        await load()
        if !Task.isCancelled { memory.markSeen(items) }
    }

    func close() { newLabels = memory.newLabels(in: items) }

    /// Moves the leftover launch file to the Trash; its program is already gone.
    func removeBroken(_ item: StartupItem, using history: HistoryStore) async {
        guard item.isProgramMissing, item.scope == .user else { return }
        changing = item.id
        defer { changing = nil }
        let title = String(localized: "Startup item \(item.label)")
        await OperationGate.shared.run(title) {
            await manager.unload(item)
            let result = await history.remove([.init(path: item.file.path, size: 0, purpose: .leftover)], title: title)
            error = result.failures.first?.reason
        }
        await load()
    }

    func toggle(_ item: StartupItem) async {
        changing = item.id
        defer { changing = nil }
        do {
            try await manager.setEnabled(!item.isEnabled, for: item)
            error = nil
        } catch { self.error = error.localizedDescription }
        await load()
    }
}
