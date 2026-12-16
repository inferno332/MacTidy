// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Asks an open app to quit and opens it again. Never forces it.
@MainActor
enum RunningApp {
    static func find(_ url: URL?) -> NSRunningApplication? {
        guard let url else { return nil }
        return NSWorkspace.shared.runningApplications.first { $0.bundleURL?.standardizedFileURL == url.standardizedFileURL }
    }

    /// False when the app is still open after the wait, for example because
    /// it asked about unsaved work.
    static func quit(_ app: NSRunningApplication, waiting seconds: Int = 10) async -> Bool {
        app.terminate()
        for _ in 0..<(seconds * 5) where !app.isTerminated {
            try? await Task.sleep(for: .milliseconds(200))
        }
        return app.isTerminated
    }

    static func reopen(_ url: URL) {
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}
