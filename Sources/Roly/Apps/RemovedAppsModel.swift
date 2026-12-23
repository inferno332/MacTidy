// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore

/// Notices apps the user removed without Roly and offers to look at the data they left.
@MainActor @Observable
final class RemovedAppsModel {
    static let enabledKey = "tellsLeftovers"
    /// An update takes the app away for a moment, so wait before believing it is gone.
    private static let patience = Duration.seconds(10)

    struct Removed: Identifiable {
        let app: InstalledApp
        let leftovers: [Leftover]
        var id: String { app.id }
    }

    /// Shown in a sheet.
    var reviewing: Removed?
    var chosen: Set<Leftover.ID> = []
    private(set) var isMoving = false
    private(set) var result: RemovalResult?
    private(set) var message: String?

    @ObservationIgnored private var found: [Removed.ID: Removed] = [:]
    @ObservationIgnored private var watcher: FolderWatcher?
    @ObservationIgnored private var roster: AppRoster?
    @ObservationIgnored private var check: Task<Void, Never>?
    private let history: HistoryStore
    private let catalog = AppCatalog()

    init(history: HistoryStore) {
        self.history = history
        Notifier.shared.onClick(.leftovers) { [weak self] id, _ in self?.review(id) }
        applySetting()
    }

    func applySetting() {
        let isOn = UserDefaults.standard.bool(forKey: Self.enabledKey)
        guard isOn != (watcher != nil) else { return }
        check?.cancel()
        guard isOn else {
            (watcher, roster) = (nil, nil)
            return
        }
        watcher = FolderWatcher(AppCatalog.defaultFolders) { [weak self] in MainActor.assumeIsolated { self?.foldersChanged() } }
        check = Task {
            let apps = await catalog.installedApps()
            if !Task.isCancelled { roster = AppRoster(apps) }
        }
    }

    private func foldersChanged() {
        // Without a first list there is nothing to compare with.
        guard roster != nil else { return }
        check?.cancel()
        check = Task {
            try? await Task.sleep(for: Self.patience)
            let now = await catalog.installedApps()
            guard !Task.isCancelled, let gone = roster?.update(to: now) else { return }
            let removed = gone.filter { !wasRemovedHere($0) }
            guard !removed.isEmpty else { return }
            // An app dragged to the desktop or another folder still needs its data.
            let all = now + (await catalog.appsElsewhere())
            for app in removed where !Self.contains(app, in: all) { await tell(app, installed: all) }
        }
    }

    private static func contains(_ app: InstalledApp, in apps: [InstalledApp]) -> Bool {
        apps.contains { $0.bundleID.lowercased() == app.bundleID.lowercased() }
    }

    /// Uninstalling with Roly already showed the data.
    private func wasRemovedHere(_ app: InstalledApp) -> Bool {
        history.batches.contains { $0.items.contains { $0.original.path == app.url.path } }
    }

    private func tell(_ app: InstalledApp, installed: [InstalledApp]) async {
        let leftovers = await catalog.leftovers(of: app, installed: installed).items
        let certain = leftovers.filter(\.isCertain)
        guard !certain.isEmpty else { return }
        found[app.id] = Removed(app: app, leftovers: leftovers)
        Notifier.shared.post(.leftovers, title: String(localized: "\(app.displayName) left data behind"),
                             body: String(localized: "\(bytes(certain.reduce(0) { $0 + $1.size })) in your Library. Review it to decide what goes."), subject: app.id)
    }

    private func review(_ id: Removed.ID) {
        PageRequest.shared.show(.apps)
        guard let removed = found[id] else { return }
        (chosen, result, message) = ([], nil, nil)
        reviewing = removed
    }

    func trash(_ removed: Removed) async {
        let data = removed.leftovers.filter { chosen.contains($0.id) }
        isMoving = true
        defer { isMoving = false }
        let title = String(localized: "Data of \(removed.app.displayName)")
        await OperationGate.shared.run(title) {
            // It may have been installed again since the notification, or be in another folder.
            let apps = await catalog.installedApps() + catalog.appsElsewhere()
            guard !Self.contains(removed.app, in: apps) else {
                message = String(localized: "\(removed.app.displayName) is installed again, so its data was not moved.")
                return
            }
            result = await history.remove(data.map { .init(path: $0.path, size: $0.size, purpose: .leftover) }, title: title)
            found[removed.id] = nil
        }
    }
}
