// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

/// Looks at accessory batteries every 15 minutes while the setting is on. One look takes a few milliseconds.
@MainActor
final class AccessoryWatch {
    static let enabledKey = "tellsAccessoryBattery"
    private var alert = AccessoryAlert()
    private var task: Task<Void, Never>?

    func applySetting() {
        let isOn = UserDefaults.standard.bool(forKey: Self.enabledKey)
        guard isOn != (task != nil) else { return }
        task?.cancel()
        task = isOn ? Task { [weak self] in
            while !Task.isCancelled {
                let found = await Task.detached { Accessories.read() }.value
                self?.tell(found)
                try? await Task.sleep(for: .seconds(15 * 60), tolerance: .seconds(60))
            }
        } : nil
    }

    private func tell(_ found: [Accessory]) {
        for item in alert.due(found) {
            Notifier.shared.post(.accessory, title: String(localized: "\(item.name) is low on battery"),
                                 body: String(localized: "\(item.percent)% left."), subject: item.name)
        }
    }
}
