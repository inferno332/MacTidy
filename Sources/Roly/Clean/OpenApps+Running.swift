// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import RolyCore

extension OpenApps {
    static func running() -> OpenApps {
        OpenApps(NSWorkspace.shared.runningApplications.compactMap { app in
            guard let id = app.bundleIdentifier, !app.isTerminated else { return nil }
            return OpenApp(bundleID: id, name: app.localizedName ?? id,
                           canQuit: app.activationPolicy == .regular && id != "com.apple.finder" && app != .current)
        })
    }
}

extension OpenApp {
    /// Asks the app to quit and waits a moment. False when it is still open,
    /// for example because it asks about unsaved work.
    @MainActor func quit() async -> Bool {
        func instances() -> [NSRunningApplication] {
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).filter { !$0.isTerminated }
        }
        return await AppQuit.quit([bundleID], timeout: .seconds(5),
                                  terminate: { _ in instances().forEach { $0.terminate() } },
                                  isOpen: { _ in !instances().isEmpty }).isEmpty
    }
}
