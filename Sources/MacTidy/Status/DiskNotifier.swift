// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import UserNotifications

/// Shows the "disk almost full" notification.
enum DiskNotifier {
    static let enabledKey = "notifiesDiskFull"
    static let lastKey = "lastDiskNotification"
    /// The notification center needs an app bundle and stops the process without one.
    private static var hasBundle: Bool { Bundle.main.bundleURL.pathExtension == "app" }

    /// Asks the user the first time; later it only returns their answer.
    nonisolated static func requestPermission() async -> Bool {
        guard hasBundle else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    nonisolated static func isAllowed() async -> Bool {
        guard hasBundle else { return false }
        return await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    @MainActor static func notify(free: Int64) {
        guard hasBundle else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Your disk is almost full")
        content.body = String(localized: "\(bytes(free)) left. Open MacTidy to see what you can clean up.")
        content.sound = .default
        let center = UNUserNotificationCenter.current()
        center.delegate = Presenter.shared
        center.add(UNNotificationRequest(identifier: "disk-almost-full", content: content, trigger: nil))
    }

    /// Without this, macOS hides the notification while MacTidy is in front.
    private final class Presenter: NSObject, UNUserNotificationCenterDelegate {
        @MainActor static let shared = Presenter()
        nonisolated func userNotificationCenter(
            _: UNUserNotificationCenter, willPresent _: UNNotification,
            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void
        ) { done([.banner, .list, .sound]) }
    }
}
