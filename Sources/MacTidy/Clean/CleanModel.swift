// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class CleanModel {
    private(set) var items: [CleanCategory: [CleanItem]] = [:]
    private(set) var hasScanned = false
    private(set) var isScanning = false
    private(set) var isMoving = false
    private(set) var warnings: [String] = []
    private(set) var phase = ""
    private(set) var result: RemovalResult?
    var selection: Set<CleanItem.ID> = []
    private var task: Task<Void, Never>?
    /// The last copy of each duplicate. Never offered under another heading.
    private var kept: Set<String> = []

    var selected: [CleanItem] { items.values.joined().filter { selection.contains($0.id) } }
    /// What moving the selection takes, with nothing counted twice.
    var moving: [CleanItem] { selected.withoutNested }
    var totalSize: Int64 { items.values.joined().reduce(0) { $0 + $1.size } }

    func scan() {
        cancel()
        items = [:]
        hasScanned = false
        selection = []
        warnings = []
        result = nil
        isScanning = true
        task = Task {
            await collect()
            guard !Task.isCancelled else { return }
            isScanning = false
            hasScanned = true
        }
    }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    private func collect() async {
        let scanner = CleanScanner()
        let days = UserDefaults.standard.integer(forKey: "sessionDays")
        phase = String(localized: "Looking for duplicates and large files…")
        let duplicates = await DuplicateFinder().scan()
        // A stopped scan must not change what a newer one shows.
        guard !Task.isCancelled else { return }
        kept = duplicates.kept
        add(duplicates.items)
        add(await scanner.largeFiles())
        guard !Task.isCancelled else { return }
        // The first look into these folders waits until the user answers macOS.
        phase = String(localized: "Looking for installer files. If macOS asks, allow access to Downloads and Desktop…")
        add(await scanner.installers())
        add(await scanner.aiSessions(olderThan: days > 0 ? days : 60))
        guard !Task.isCancelled else { return }
        phase = String(localized: "Looking for data from removed apps…")
        add(await OrphanScanner().scan(installed: await AppCatalog().installedApps()))
        guard !Task.isCancelled else { return }
        phase = String(localized: "Looking for caches. This can take about a minute…")
        do {
            let mole = try MoleCLI.locate()
            // Both take long and do not depend on each other.
            async let builds = mole.purgePreview()
            let caches = scanner.caches(from: try await mole.cleanPreview())
            guard !Task.isCancelled else { return }
            add(caches)
            phase = String(localized: "Looking for project build folders…")
            // Mole can list the same build folder in both previews.
            let known = Set(caches.flatMap(\.requests).map(\.path))
            add(scanner.projects(from: try await builds).filter { !known.contains($0.location) })
        } catch {
            if !Task.isCancelled { warnings.append(error.localizedDescription) }
        }
    }

    private func add(_ new: [CleanItem]) {
        guard !Task.isCancelled else { return }
        let protected = ProtectedPaths().load()
        // Mole and the orphan search can report the same cache.
        let known = Set(items.values.joined().flatMap(\.requests).map(\.path))
        let usable = new.usable(listed: known, kept: kept, protected: protected)
        items.merge(Dictionary(grouping: usable, by: \.category)) { $0 + $1 }
    }

    /// Leaves out what a search hides, so nothing is selected unseen.
    func selectRebuildable(matching filter: CleanFilter) {
        selection.formUnion(items.filter { $0.key.isRebuildable }.values.joined().filter(filter.matches).map(\.id))
    }

    /// Hides the item now and refuses to move it later.
    func protect(_ item: CleanItem) {
        let store = ProtectedPaths()
        do {
            try store.save(store.load() + item.requests.map(\.path))
            selection.remove(item.id)
            items[item.category]?.removeAll { $0.id == item.id }
            if items[item.category]?.isEmpty == true { items[item.category] = nil }
        } catch { warnings = [error.localizedDescription] }
    }

    func dismissResult() { result = nil }

    func size(of category: CleanCategory) -> Int64 { (items[category] ?? []).reduce(0) { $0 + $1.size } }

    func moveSelected(using history: HistoryStore) async {
        let chosen = moving, ids = selection
        isMoving = true
        defer { isMoving = false }
        let outcome = await history.remove(chosen.flatMap(\.requests).map(\.removal), title: String(localized: "Clean up \(chosen.count) items"))
        result = outcome
        // Also drops rows that were not selected but sat inside a moved folder.
        items = items.mapValues { list in
            list.compactMap { $0.keeping { FileManager.default.fileExists(atPath: $0.path) } }
        }.filter { !$0.value.isEmpty }
        selection.subtract(ids)
    }
}
