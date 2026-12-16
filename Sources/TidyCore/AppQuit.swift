// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Asks apps to quit and waits for them. It never forces one to quit: an app
/// that asks about unsaved work simply stays open.
public enum AppQuit {
    /// Returns the apps that are still open after `timeout`.
    @MainActor
    public static func quit<ID: Hashable>(
        _ ids: [ID],
        timeout: Duration = .seconds(10),
        interval: Duration = .milliseconds(250),
        terminate: (ID) -> Void,
        isOpen: (ID) -> Bool,
        sleep: (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) async -> [ID] {
        ids.filter(isOpen).forEach(terminate)
        var waited = Duration.zero
        while waited < timeout, ids.contains(where: isOpen) {
            await sleep(interval)
            waited += interval
        }
        return ids.filter(isOpen)
    }
}
