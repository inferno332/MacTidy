// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import UserNotifications

/// Sends MacTidy's notifications and says what a click on each one does.
@MainActor
final class Notifier: NSObject {
    static let shared = Notifier()

    enum Kind: String, CaseIterable {
        case diskFull = "disk-almost-full", leftovers, microphone, camera, accessory, finished, keepAwake = "keep-awake"

        /// The button under the notification, when there is one.
        var action: String? {
            switch self {
            case .diskFull: String(localized: "Clean Up")
            case .leftovers: String(localized: "Review…")
            case .microphone: String(localized: "Mute This App")
            case .camera, .accessory, .finished, .keepAwake: nil
            }
        }
        /// Muting is done without bringing MacTidy up.
        var opensApp: Bool { self != .microphone }
    }

    /// The notification center needs an app bundle and stops the process without one.
    private static var hasBundle: Bool { Bundle.main.bundleURL.pathExtension == "app" }
    /// What a click does. Gets the subject given to `post`, and whether the button was used.
    private var handlers: [Kind: (_ subject: String, _ usedButton: Bool) -> Void] = [:]

    /// Asks the user the first time; later it only returns their answer.
    nonisolated static func requestPermission() async -> Bool {
        guard await hasBundle else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    nonisolated static func isAllowed() async -> Bool {
        guard await hasBundle else { return false }
        return await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    /// Call at launch: a click on a notification can start the app, and the
    /// answer must find a delegate.
    func install() {
        guard Self.hasBundle else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(Set(Kind.allCases.map { kind in
            let actions = kind.action.map { [UNNotificationAction(identifier: "main", title: $0, options: kind.opensApp ? .foreground : [])] } ?? []
            return UNNotificationCategory(identifier: kind.rawValue, actions: actions, intentIdentifiers: [])
        }))
    }

    func onClick(_ kind: Kind, do handler: @escaping (_ subject: String, _ usedButton: Bool) -> Void) { handlers[kind] = handler }

    /// Replaces an earlier notification of the same kind about the same subject.
    func post(_ kind: Kind, title: String, body: String, subject: String = "", hasSound: Bool = false) {
        guard Self.hasBundle else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = kind.rawValue
        content.userInfo = ["subject": subject]
        if hasSound { content.sound = .default }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: kind.rawValue + subject, content: content, trigger: nil))
    }

    static let tellsFinishedKey = "tellsFinished"

    /// Says that something long is done, only while the user works in another app.
    func finished(_ title: String, body: String, on page: Page) {
        guard UserDefaults.standard.bool(forKey: Self.tellsFinishedKey), !NSApp.isActive else { return }
        post(.finished, title: title, body: body, subject: page.rawValue)
    }

    private func open(_ category: String, subject: String, usedButton: Bool) {
        guard let kind = Kind(rawValue: category) else { return }
        if let handler = handlers[kind] { handler(subject, usedButton) } else { PageRequest.shared.show(Page(rawValue: subject)) }
    }
}

extension Notifier: UNUserNotificationCenterDelegate {
    /// Shows the notification while MacTidy is in front too.
    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter, willPresent _: UNNotification,
        withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void
    ) { done([.banner, .list, .sound]) }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        let category = content.categoryIdentifier, subject = content.userInfo["subject"] as? String ?? ""
        let usedButton = response.actionIdentifier != UNNotificationDefaultActionIdentifier
        await MainActor.run { Notifier.shared.open(category, subject: subject, usedButton: usedButton) }
    }
}
