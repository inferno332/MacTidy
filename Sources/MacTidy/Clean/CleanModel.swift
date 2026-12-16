// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class CleanModel {
    private(set) var items: [CleanCategory: [CleanItem]] = [:]
    /// Large data to look at elsewhere. Never part of a total or a selection.
    private(set) var managed: [ManagedItem] = []
    /// Nil when sessions are not listed.
    private(set) var sessionDays: Int?
    private(set) var freeSpace: Int64?
    private(set) var hasScanned = false
    private(set) var isScanning = false
    private(set) var isMoving = false
    private(set) var warnings: [String] = []
    private(set) var phase = ""
    private(set) var result: RemovalResult?
    private(set) var openApps = OpenApps()
    private(set) var isMoleMissing = false
    private(set) var skipped: Skipped?
    var selection: Set<CleanItem.ID> = []
    private var task: Task<Void, Never>?
    /// The last copy of each duplicate. Never offered under another heading.
    private var kept: Set<String> = []

    /// The last "Always Skip", kept until the next action so it can be undone.
    struct Skipped { let title: String, paths: Set<String>, items: [CleanItem] }

    var selected: [CleanItem] { items.values.joined().filter { selection.contains($0.id) } }
    /// What moving the selection takes, with nothing counted twice.
    var moving: [CleanItem] { selected.withoutNested }
    var totalSize: Int64 { items.values.joined().reduce(0) { $0 + $1.size } }

    /// With sessions turned off the results stay, since the menu to turn them on is there.
    var hasResults: Bool { !items.isEmpty || !managed.isEmpty || (hasScanned && sessionDays == nil) }

    func scan() {
        cancel()
        managed = []
        sessionDays = SessionAge.saved
        items = [:]
        hasScanned = false
        selection = []
        warnings = []
        result = nil
        skipped = nil
        checkMole()
        checkOpenApps()
        isScanning = true
        task = Task {
            await collect()
            guard !Task.isCancelled else { return }
            isScanning = false
            hasScanned = true
            Notifier.shared.finished(String(localized: "The scan is done"), body: String(localized: "\(bytes(totalSize)) can be cleaned up."), on: .clean)
        }
    }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    private func collect() async {
        let scanner = CleanScanner()
        // Mole takes the longest and depends on nothing below, so it starts right away.
        let mole = try? MoleCLI.locate()
        async let cacheSearch = mole?.cleanPreview()
        async let builds = mole?.purgePreview()
        phase = String(localized: "Looking for duplicates and large files…")
        let duplicates = await DuplicateFinder().scan()
        // A stopped scan must not change what a newer one shows.
        guard !Task.isCancelled else { return }
        kept = duplicates.kept
        await add(duplicates.items)
        await add(await scanner.largeFiles())
        guard !Task.isCancelled else { return }
        // The first look into these folders waits until the user answers macOS.
        phase = String(localized: "Looking for installer files. If macOS asks, allow access to Downloads and Desktop…")
        let apps = await AppCatalog().installedApps()
        await add(await scanner.installers(installed: apps))
        if let sessionDays { await add(await scanner.aiSessions(olderThan: sessionDays)) }
        guard !Task.isCancelled else { return }
        phase = String(localized: "Looking for data from removed apps…")
        await add(await OrphanScanner().scan(installed: apps))
        // The page says what is left out without it.
        guard !Task.isCancelled, mole != nil else { return }
        phase = String(localized: "Looking for caches. This can take about a minute…")
        do {
            guard let preview = try await cacheSearch else { return }
            let caches = scanner.caches(from: preview.entries)
            guard !Task.isCancelled else { return }
            await add(caches)
            phase = String(localized: "Looking for project build folders…")
            // Mole can list the same build folder in both previews.
            let known = Set(caches.flatMap(\.requests).map(\.path))
            managed = preview.managed.filter { !known.contains($0.path) }
            await add(scanner.projects(from: try await builds ?? []).filter { !known.contains($0.location) })
        } catch {
            if !Task.isCancelled { warnings.append(error.localizedDescription) }
        }
    }

    private func add(_ found: [CleanItem]) async {
        let new = await found.checkingSync()
        guard !Task.isCancelled else { return }
        let protected = ProtectedPaths().load()
        // Mole and the orphan search can report the same cache.
        let known = Set(items.values.joined().flatMap(\.requests).map(\.path))
        let usable = new.usable(listed: known, kept: kept, protected: protected)
        items.merge(Dictionary(grouping: usable, by: \.category)) { $0 + $1 }
    }

    /// Searches for sessions again and leaves every other group as it is.
    func listSessions(olderThan days: Int?) {
        cancel()
        SessionAge.saved = days
        sessionDays = days
        skipped = nil
        drop(items[.aiSession] ?? [])
        guard let days else { return }
        phase = String(localized: "Looking for AI sessions…")
        isScanning = true
        task = Task {
            await add(await CleanScanner().aiSessions(olderThan: days))
            guard !Task.isCancelled else { return }
            isScanning = false
        }
    }

    func checkFreeSpace() {
        var sampler = LiveSampler()
        freeSpace = sampler.diskUsage().map { $0.total - $0.used }
    }

    func checkMole() { isMoleMissing = !MoleCLI.isInstalled }

    /// Runs with every launch and quit: files of an open app cannot stay selected.
    func checkOpenApps() {
        let before = openApps, now = OpenApps.running(), all = items.values.joined()
        openApps = now
        selection.subtract(all.filter { now.owner(of: $0) != nil }.map(\.id))
        let freed = all.filter { before.owner(of: $0) != nil && now.owner(of: $0) == nil }
        if !freed.isEmpty { Task { await remeasure(freed) } }
    }

    /// An app writes its caches once more when it quits.
    private func remeasure(_ freed: [CleanItem]) async {
        for item in freed {
            let fresh = await item.remeasured()
            guard let list = items[item.category], let index = list.firstIndex(where: { $0 == item }) else { continue }
            if let fresh { items[item.category]?[index] = fresh } else { drop([item]) }
        }
    }

    func quit(_ app: OpenApp) async {
        warnings = []
        let hasQuit = await app.quit()
        checkOpenApps()
        if !hasQuit { warnings = [String(localized: "\(app.name) has not quit. It may be asking you to save changes.")] }
    }

    /// Replaces the selection. Leaves out what a search hides, so nothing is selected unseen.
    func select(_ categories: [CleanCategory], matching filter: CleanFilter) {
        selection = Set(categories.flatMap { items[$0] ?? [] }.filter { filter.matches($0) && openApps.owner(of: $0) == nil }.map(\.id))
    }

    /// Hides the item now and refuses to move it later.
    func protect(_ item: CleanItem) {
        let store = ProtectedPaths(), saved = store.load(), paths = item.skipPaths()
        do {
            try store.save(saved + paths)
            // A skipped folder can hold files of another row.
            let hidden = items.values.joined().filter { row in row.requests.contains { ProtectedPaths.blocks($0.path, paths) } }
            drop(hidden)
            skipped = Skipped(title: item.title, paths: Set(paths).subtracting(saved), items: hidden)
        } catch { warnings = [error.localizedDescription] }
    }

    func undoSkip() {
        guard let last = skipped else { return }
        let store = ProtectedPaths()
        do {
            try store.save(store.load().filter { !last.paths.contains($0) })
            items.merge(Dictionary(grouping: last.items, by: \.category)) { $0 + $1 }
            skipped = nil
        } catch { warnings = [error.localizedDescription] }
    }

    private func drop(_ gone: [CleanItem]) {
        let ids = Set(gone.map(\.id))
        selection.subtract(ids)
        items = items.mapValues { $0.filter { !ids.contains($0.id) } }.filter { !$0.value.isEmpty }
    }

    func dismissResult() { result = nil }

    func size(of category: CleanCategory) -> Int64 { (items[category] ?? []).reduce(0) { $0 + $1.size } }

    func moveSelected(using history: HistoryStore) async {
        let chosen = moving, ids = selection
        guard !chosen.isEmpty else { return }
        skipped = nil
        isMoving = true
        defer { isMoving = false }
        let title = String(localized: "Clean up \(chosen.count) items")
        let outcome = await OperationGate.shared.run(title) {
            await history.remove(chosen.flatMap(\.requests).map(\.removal), title: title) {
                // An app may have opened after the files were selected.
                OpenApps.running().owner(of: $0)?.name
            }
        }
        guard let outcome else { return }
        result = outcome
        // Also drops rows that were not selected but sat inside a moved folder.
        items = items.mapValues { list in
            list.compactMap { $0.keeping { FileManager.default.fileExists(atPath: $0.path) } }
        }.filter { !$0.value.isEmpty }
        selection.subtract(ids)
    }
}
