// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Tells the user what Keep Awake did while they were not looking. It only
/// speaks if they allowed notifications.
enum AwakeNotice {
    /// The system asks the first time and remembers the answer.
    static func askPermission() {
        Task { _ = await Notifier.requestPermission() }
    }

    @MainActor static func post(_ title: String, body: String) {
        Task { if await Notifier.isAllowed() { Notifier.shared.post(.keepAwake, title: title, body: body) } }
    }
}
