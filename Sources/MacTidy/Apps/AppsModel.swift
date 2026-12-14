// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

@MainActor @Observable
final class AppsModel {
    private(set) var apps: [InstalledApp] = []
    private(set) var sizes: [InstalledApp.ID: Int64] = [:]
    /// Data found for each selected app.
    private var found: [InstalledApp.ID: [Leftover]] = [:]
    private(set) var isLoading = false
    private(set) var isFindingLeftovers = false
    private(set) var isMoving = false
    private(set) var message: String?
    private(set) var result: RemovalResult?
    var selectedIDs: Set<InstalledApp.ID> = []
    var chosenLeftovers: Set<Leftover.ID> = []
    /// Clears the data but leaves the app installed.
    var keepsApp = false
    private var runningIDs: Set<InstalledApp.ID> = []
    /// The selection that `keepsApp` and `message` belong to.
    @ObservationIgnored private var inspectedIDs: Set<InstalledApp.ID> = []
    private let catalog = AppCatalog()

    var selectedApps: [InstalledApp] { apps.filter { selectedIDs.contains($0.id) } }
    /// Set only while exactly one app is selected.
    var selected: InstalledApp? {
        let apps = selectedApps
        return apps.count == 1 ? apps[0] : nil
    }
    var isBatch: Bool { selectedApps.count > 1 }
    var leftovers: [Leftover] { selected.flatMap { found[$0.id] } ?? [] }
    var selectedSize: Int64 {
        (keepsApp ? 0 : selected.flatMap { sizes[$0.id] } ?? 0)
            + selectedData.reduce(0) { $0 + $1.size }
    }

    var removalCount: Int { (keepsApp ? 0 : 1) + selectedData.count }
    private var selectedData: [Leftover] { leftovers.filter { chosenLeftovers.contains($0.id) } }

    /// What uninstalling every selected app would move.
    var plan: UninstallPlan {
        UninstallPlan(entries: selectedApps.map { app in
            .init(app: app, size: sizes[app.id] ?? 0, leftovers: found[app.id] ?? [], isRunning: runningIDs.contains(app.id))
        }, chosen: chosenLeftovers)
    }

    private func running(_ app: InstalledApp) -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID)
            .filter { $0.bundleURL?.path == app.url.path && !$0.isTerminated }
    }

    /// Refreshed with every launch and quit. Covers all apps, not only selected ones.
    private var openPaths: Set<String> = []
    func isRunning(_ app: InstalledApp) -> Bool { openPaths.contains(app.url.path) }

    var isSelectedRunning: Bool { selected.map { runningIDs.contains($0.id) } ?? false }
    func checkRunning() {
        runningIDs = Set(selectedApps.filter { !running($0).isEmpty }.map(\.id))
        let open = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.path })
        if open != openPaths { openPaths = open }
    }

    func quit(_ app: InstalledApp) async {
        running(app).forEach { $0.terminate() }
        // The app may ask about unsaved work first.
        for _ in 0..<20 where !running(app).isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
        checkRunning()
        // The selection may have changed while waiting.
        guard selectedIDs.contains(app.id) else { return }
        message = running(app).isEmpty ? nil : String(localized: "\(app.name) has not quit. It may be asking you to save changes.")
    }

    func load() async {
        isLoading = true
        apps = await catalog.installedApps()
        isLoading = false
        let gone = selectedIDs.subtracting(apps.map(\.id))
        if !gone.isEmpty { selectedIDs.subtract(gone) }
        for app in apps where sizes[app.id] == nil { guard await measure(app) else { return } }
    }

    /// False when cancelled: a size counted halfway must not be kept.
    private func measure(_ app: InstalledApp) async -> Bool {
        let size = await Self.size(of: app.url)
        guard !Task.isCancelled else { return false }
        sizes[app.id] = size
        return true
    }

    func dismissResult() { result = nil }

    private nonisolated static func size(of url: URL) async -> Int64 { FileSize.allocated(at: url) }

    /// Runs again whenever the selection changes; the old search is cancelled.
    /// Apps that stay selected keep their results and the user's choices.
    func findLeftovers() async {
        let ids = selectedIDs
        found = found.filter { ids.contains($0.key) }
        chosenLeftovers.formIntersection(found.values.joined().filter { ids.count == 1 || $0.isCertain }.map(\.id))
        if inspectedIDs != ids {
            inspectedIDs = ids
            keepsApp = false
            message = nil
        }
        checkRunning()
        isFindingLeftovers = true
        for app in selectedApps where found[app.id] == nil {
            let items = await catalog.leftovers(of: app, installed: apps)
            // A newer search owns the state once the selection changed.
            guard !Task.isCancelled, selectedIDs == ids else { return }
            guard found[app.id] == nil else { continue }
            found[app.id] = items
            chosenLeftovers.formUnion(items.filter(\.isCertain).map(\.id))
        }
        // The total must not leave out an app that is still being measured.
        for app in selectedApps where sizes[app.id] == nil {
            guard await measure(app), selectedIDs == ids else { return }
        }
        isFindingLeftovers = false
    }

    func uninstall(using history: HistoryStore) async {
        guard let app = selected else { return }
        // Moving the files of an open app can lose its unsaved work.
        checkRunning()
        guard !isSelectedRunning else {
            message = String(localized: "\(app.name) is open. Quit it and try again.")
            return
        }
        isMoving = true
        defer { isMoving = false }
        let data = selectedData
        if keepsApp {
            result = await removeData(data, of: app, using: history)
            found[app.id] = nil
            keepsApp = false
            await findLeftovers()
            return
        }
        var outcome = await removeApp(app, using: history)
        // Keep the data when the app itself could not be moved.
        if !outcome.moved.isEmpty {
            await unloadJobs(in: data)
            let rest = await removeData(data, of: app, using: history)
            outcome.moved += rest.moved
            outcome.failures += rest.failures
            forget([app.id])
        }
        result = outcome
    }

    /// Takes the plan that was on screen, so nothing else is moved.
    func uninstall(_ plan: UninstallPlan, using history: HistoryStore) async {
        isMoving = true
        defer { isMoving = false }
        var outcome = RemovalResult(), moved: Set<InstalledApp.ID> = [], open = plan.skipped.map(\.app.name)
        for app in plan.removable.map(\.app) {
            // It may have been opened since the list was shown.
            guard running(app).isEmpty else { open.append(app.name); continue }
            let part = await removeApp(app, using: history)
            if !part.moved.isEmpty { moved.insert(app.id) }
            outcome.moved += part.moved
            outcome.failures += part.failures
        }
        let data = plan.data(afterMoving: moved)
        await unloadJobs(in: data.flatMap(\.items))
        for (app, items) in data {
            let part = await removeData(items, of: app, using: history)
            outcome.moved += part.moved
            outcome.failures += part.failures
        }
        forget(moved)
        checkRunning()
        // Keeps the message through the search that the new selection starts.
        inspectedIDs = selectedIDs
        result = outcome
        message = open.isEmpty ? nil : String(localized: "Not uninstalled because still open: \(open.formatted(.list(type: .and))). Quit and try again.")
    }

    private func removeApp(_ app: InstalledApp, using history: HistoryStore) async -> RemovalResult {
        await history.remove(
            [.init(path: app.url.path, size: sizes[app.id] ?? 0, purpose: .app)], title: String(localized: "Uninstall \(app.name)"))
    }

    private func removeData(_ data: [Leftover], of app: InstalledApp, using history: HistoryStore) async -> RemovalResult {
        await history.remove(
            data.map { .init(path: $0.path, size: $0.size, purpose: .leftover) }, title: String(localized: "Data of \(app.name)"))
    }

    private func unloadJobs(in data: [Leftover]) async {
        let files = Set(data.map(\.path))
        guard !files.isEmpty else { return }
        let jobs = StartupManager()
        for item in await jobs.items() where files.contains(item.file.path) { await jobs.unload(item) }
    }

    private func forget(_ ids: Set<InstalledApp.ID>) {
        apps.removeAll { ids.contains($0.id) }
        selectedIDs.subtract(ids)
    }
}
