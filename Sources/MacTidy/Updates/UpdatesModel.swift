// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

@MainActor @Observable
final class UpdatesModel {
    private(set) var updates: [AppUpdate] = []
    private(set) var hasChecked = false
    private(set) var isChecking = false
    private(set) var upgrading: AppUpdate.ID?
    private(set) var error: String?
    private(set) var ignored = Set(UserDefaults.standard.stringArray(forKey: "ignoredUpdates") ?? [])
    private let checker = UpdateChecker()

    var visible: [AppUpdate] { updates.filter { !ignored.contains($0.id) } }
    var hiddenCount: Int { updates.count - visible.count }
    /// Homebrew is the only source that installs without opening another app.
    var automatic: [AppUpdate] { visible.filter { if case .homebrew = $0.source { true } else { false } } }

    func ignore(_ update: AppUpdate) { setIgnored(ignored.union([update.id])) }
    func showIgnored() { setIgnored([]) }
    private func setIgnored(_ new: Set<String>) {
        ignored = new
        UserDefaults.standard.set(Array(new), forKey: "ignoredUpdates")
    }

    func applyAll() async {
        var failures: [String] = []
        for update in automatic {
            await apply(update)
            if let error { failures.append("\(update.name): \(error)") }
        }
        error = failures.isEmpty ? nil : failures.joined(separator: "\n")
    }

    func check() async {
        isChecking = true
        error = nil
        let apps = await AppCatalog().installedApps()
        async let online = checker.online(for: apps)
        var found: [AppUpdate] = []
        do { found = try await checker.homebrew() } catch { self.error = error.localizedDescription }
        updates = UpdateChecker.merge(online: await online, homebrew: found, apps: apps)
        isChecking = false
        hasChecked = true
    }

    func apply(_ update: AppUpdate) async {
        switch update.source {
        case let .homebrew(name, isCask):
            upgrading = update.id
            defer { upgrading = nil }
            do {
                try await checker.upgrade(name, isCask: isCask)
                updates.removeAll { $0.id == update.id }
                error = nil
            } catch { self.error = error.localizedDescription }
        case let .appStore(page):
            var parts = URLComponents(url: page, resolvingAgainstBaseURL: false)
            parts?.scheme = "macappstore"
            if let url = parts?.url { NSWorkspace.shared.open(url) }
        case let .sparkle(app):
            // The app's own updater verifies the download, so leave it to that.
            NSWorkspace.shared.open(app)
        }
    }
}
