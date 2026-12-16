// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

extension AppsModel {
    func running(_ app: InstalledApp) -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID)
            .filter { $0.bundleURL?.path == app.url.path && !$0.isTerminated }
    }

    /// Asks the open apps among `apps` to quit and waits up to 10 seconds.
    /// Returns those still open. MacTidy never quits itself.
    func quit(_ apps: [InstalledApp]) async -> [InstalledApp] {
        let byID = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        let open = await AppQuit.quit(
            apps.map(\.id),
            terminate: { id in byID[id].map { running($0).filter { $0 != .current }.forEach { $0.terminate() } } },
            isOpen: { id in byID[id].map { !running($0).isEmpty } ?? false })
        checkRunning()
        return open.compactMap { byID[$0] }
    }
}
