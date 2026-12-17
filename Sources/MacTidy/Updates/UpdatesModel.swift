// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

@MainActor @Observable
final class UpdatesModel {
    enum Progress: Equatable { case queued, updating, updated, failed(UpdateFailure) }
    struct Batch { var done = 0; let total: Int }

    private(set) var updates: [AppUpdate] = []
    private(set) var hasChecked = false
    private(set) var isChecking = false
    private(set) var checkedAt: Date?
    private(set) var lastCheck = UpdateCheck()
    private(set) var upToDate: [InstalledApp] = []
    private(set) var withoutSource: [InstalledApp] = []
    private(set) var progress: [AppUpdate.ID: Progress] = [:]
    private(set) var batch: Batch?
    private(set) var isStopping = false
    private(set) var skipped = SkippedUpdates()
    private let checker = UpdateChecker()
    private let records = JSONStore<UpdateRecord>(name: "updates.json")

    init() {
        guard let record = records.load() else { return }
        updates = record.updates
        checkedAt = record.date
        hasChecked = true
        dropSettled()
    }

    /// Takes out what was installed outside MacTidy since the check.
    func dropSettled() {
        guard !isBusy, !isChecking else { return }
        let left = updates.filter { progress[$0.id] != nil || !UpdateChecker.isSettled($0) }
        guard left.count < updates.count else { return }
        updates = left
        persist()
    }

    /// Finished rows stay at the bottom until the next check.
    var visible: [AppUpdate] {
        let shown = updates.filter { !skipped.hides($0) }
        return shown.filter { progress[$0.id] != .updated } + shown.filter { progress[$0.id] == .updated }
    }
    var hasCoverage: Bool { !upToDate.isEmpty || !withoutSource.isEmpty }
    var hidden: [AppUpdate] { updates.filter(skipped.hides) }
    var pendingCount: Int { visible.count { progress[$0.id] != .updated } }
    var isBusy: Bool { batch != nil || progress.values.contains { $0 == .updating || $0 == .queued } }
    /// Homebrew is the only source that installs without opening another app.
    var automatic: [AppUpdate] {
        visible.filter { if case .homebrew = $0.source { progress[$0.id] != .updated } else { false } }
    }
    /// Apps that would be closed by the update.
    var openApps: [AppUpdate] { automatic.filter(isOpen) }

    /// What went wrong with the last check, if anything.
    var problem: String? {
        if lastCheck.isOffline { return String(localized: "Could not reach the update servers. Check your connection and try again.") }
        guard !lastCheck.failed.isEmpty else { return nil }
        let names = lastCheck.failed.prefix(5).formatted(.list(type: .and))
        let more = lastCheck.failed.count - 5
        return more > 0
            ? String(localized: "\(lastCheck.failed.count) apps could not be checked: \(names) and \(more) more.")
            : String(localized: "\(lastCheck.failed.count) apps could not be checked: \(names).")
    }

    func isOpen(_ update: AppUpdate) -> Bool {
        if case .homebrew(_, true) = update.source { RunningApp.find(update.app) != nil } else { false }
    }

    func skipVersion(_ update: AppUpdate) { change { $0.skipVersion(of: update) } }
    func ignoreApp(_ update: AppUpdate) { change { $0.ignoreApp(update) } }
    func showAgain(_ update: AppUpdate) { change { $0.show(update) } }
    private func change(_ edit: (inout SkippedUpdates) -> Void) {
        edit(&skipped)
        skipped.save()
    }

    func check() async {
        isChecking = true
        progress = [:]
        let apps = await AppCatalog().installedApps()
        async let online = checker.online(for: apps)
        var homebrew: [AppUpdate] = []
        var homebrewFailed = false
        do { homebrew = try await checker.homebrew() } catch { homebrewFailed = true }
        var result = await online
        if UpdateChecker.hasHomebrew {
            result.asked += 1
            if homebrewFailed { result.failed.append("Homebrew") }
        }
        result.updates = UpdateChecker.merge(online: result.updates, homebrew: homebrew, apps: apps).filter { !UpdateChecker.isSettled($0) }
        lastCheck = result
        if !result.isOffline {
            upToDate = UpdateCoverage.upToDate(apps: apps, check: result, homebrewAnswered: !homebrewFailed)
            withoutSource = UpdateCoverage.withoutSource(apps: apps)
        }
        // Without a connection the old list is still the best there is.
        if !result.isOffline {
            updates = result.updates
            checkedAt = .now
            persist()
        }
        isChecking = false
        hasChecked = true
    }

    private func persist() {
        try? records.save(UpdateRecord(date: checkedAt ?? .now, updates: updates.filter { progress[$0.id] != .updated }))
    }

    /// Updates all that Homebrew can do, except the open apps the user chose to leave.
    func applyAll(leaving left: Set<AppUpdate.ID>) async {
        let queue = automatic.filter { !left.contains($0.id) }
        guard !queue.isEmpty else { return }
        batch = Batch(total: queue.count)
        isStopping = false
        queue.forEach { progress[$0.id] = .queued }
        await OperationGate.shared.run(String(localized: "Update \(queue.count) with Homebrew")) {
            for update in queue where !isStopping {
                await install(update)
                batch?.done += 1
            }
        }
        for update in queue where progress[update.id] == .queued { progress[update.id] = nil }
        batch = nil
        isStopping = false
        let updated = queue.count { progress[$0.id] == .updated }
        guard updated > 0 else { return }
        Notifier.shared.finished(String(localized: "The updates are done"), body: String(localized: "\(updated) of \(queue.count) were installed."), on: .updates)
    }

    /// Lets the update that is running finish, and starts no other.
    func stop() { isStopping = true }

    func apply(_ update: AppUpdate) async {
        switch update.source {
        case .homebrew:
            progress[update.id] = .queued
            let didRun: Void? = await OperationGate.shared.run(String(localized: "Update \(update.name)")) { await install(update) }
            if didRun == nil { progress[update.id] = nil }
        case let .appStore(page):
            var parts = URLComponents(url: page, resolvingAgainstBaseURL: false)
            parts?.scheme = "macappstore"
            if let url = parts?.url { NSWorkspace.shared.open(url) }
        case let .sparkle(app), let .electron(app):
            // The app's own updater verifies the download, so leave it to that.
            NSWorkspace.shared.open(app)
        }
    }

    private func install(_ update: AppUpdate) async {
        guard case let .homebrew(name, isCask) = update.source else { return }
        progress[update.id] = .updating
        var reopen: URL?
        if isCask, let running = RunningApp.find(update.app) {
            guard await RunningApp.quit(running) else {
                progress[update.id] = .failed(UpdateFailure(
                    summary: String(localized: "\(update.name) did not quit, so it was not updated. Close it and try again.")))
                return
            }
            reopen = update.app
        }
        do {
            try await checker.upgrade(name, isCask: isCask)
            progress[update.id] = .updated
            persist()
        } catch {
            progress[update.id] = .failed(error as? UpdateFailure ?? UpdateFailure(summary: error.localizedDescription))
        }
        if let reopen { RunningApp.reopen(reopen) }
    }
}
