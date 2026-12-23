// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore

@MainActor @Observable
final class StartupModel {
    private(set) var items: [StartupItem] = []
    private(set) var isLoading = false
    private(set) var changing: StartupItem.ID?
    /// Filled in after the list, because each job takes its own question to launchd.
    private(set) var runtimes: [StartupItem.ID: StartupRuntime] = [:]
    /// Background items inside apps, for the Startup Items page only.
    private(set) var embedded: [EmbeddedItem] = []
    private(set) var embeddedRuntimes: [EmbeddedItem.ID: StartupRuntime] = [:]
    private(set) var error: String?
    /// Items added since the user last opened the Startup Items page.
    private(set) var newLabels: Set<String> = []
    private let manager = StartupManager()
    private let memory = StartupMemory()

    /// The list alone, which is all the overview shows.
    func load() async {
        isLoading = true
        items = await manager.items()
        // Badges stay until the page closes, although its items are already seen.
        newLabels = newLabels.intersection(items.map(\.label)).union(memory.newLabels(in: items))
        isLoading = false
    }

    /// Also asks launchd about each job, which starts one process per item.
    private func loadAll() async {
        await load()
        runtimes = await manager.runtimes(of: items)
    }

    /// For the Startup Items page: what it lists counts as seen.
    func show() async {
        await loadAll()
        if !Task.isCancelled { memory.markSeen(items) }
        embedded = await Self.findEmbedded()
        embeddedRuntimes = await manager.runtimes(of: embedded)
    }

    /// Reads a few files in every app, so it stays off the main thread.
    private nonisolated static func findEmbedded() async -> [EmbeddedItem] {
        await Task.detached { EmbeddedItem.find(in: AppCatalog().appURLs()) }.value
            .sorted { $0.appName.localizedStandardCompare($1.appName) == .orderedAscending }
    }

    func close() { newLabels = memory.newLabels(in: items) }

    /// Moves the leftover launch file to the Trash; its program is already gone.
    func removeBroken(_ item: StartupItem, using history: HistoryStore) async {
        guard item.isRemovable else { return }
        changing = item.id
        defer { changing = nil }
        let title = String(localized: "Startup item \(item.label)")
        await OperationGate.shared.run(title) {
            guard manager.isStillBroken(item) else {
                error = String(localized: "\(item.displayName) has changed, so nothing was moved.")
                return
            }
            let result = await history.remove([.init(path: item.file.path, size: 0, purpose: .leftover)], title: title)
            error = result.failures.first?.reason
        }
        await loadAll()
    }

    func toggle(_ item: StartupItem) async {
        changing = item.id
        defer { changing = nil }
        do {
            try await manager.setEnabled(!item.isEnabled, for: item)
            error = nil
        } catch { self.error = error.localizedDescription }
        await loadAll()
    }
}
