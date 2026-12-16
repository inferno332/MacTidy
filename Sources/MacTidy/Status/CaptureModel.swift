// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

/// Tells when an app starts to use the microphone or a camera. It listens only while the setting is on.
@MainActor @Observable
final class CaptureModel {
    static let enabledKey = "tellsCapture"
    /// App names, one per line.
    static let mutedKey = "mutedCaptureApps"

    /// What is in use now. Empty while the setting is off.
    private(set) var use = CaptureUse()
    @ObservationIgnored private var monitor: CaptureMonitor?
    @ObservationIgnored private var alerts = CaptureAlerts()

    static func names(_ text: String) -> Set<String> { Set(text.split(separator: "\n").map(String.init)) }
    static func text(_ names: Set<String>) -> String { names.sorted().joined(separator: "\n") }
    private var muted: Set<String> {
        get { Self.names(UserDefaults.standard.string(forKey: Self.mutedKey) ?? "") }
        set { UserDefaults.standard.set(Self.text(newValue), forKey: Self.mutedKey) }
    }

    init() {
        Notifier.shared.onClick(.microphone) { [weak self] app, usedButton in
            if usedButton { self?.muted.insert(app) } else { PageRequest.shared.show(.processes) }
        }
        applySetting()
    }

    func applySetting() {
        let isOn = UserDefaults.standard.bool(forKey: Self.enabledKey)
        guard isOn != (monitor != nil) else { return }
        guard isOn else {
            monitor?.stop()
            monitor = nil
            use = CaptureUse()
            return
        }
        use = CaptureMonitor.read()
        alerts = CaptureAlerts(use)
        monitor = CaptureMonitor { [weak self] in self?.update($0) }
    }

    private func update(_ new: CaptureUse) {
        if new != use { use = new }
        for event in alerts.update(new, muted: muted) {
            switch event {
            case let .microphone(app):
                Notifier.shared.post(.microphone, title: String(localized: "\(app) uses the microphone"),
                                     body: String(localized: "It started just now."), subject: app)
            case .camera:
                Notifier.shared.post(.camera, title: String(localized: "A camera is on"), body: String(localized: "It started just now."))
            }
        }
    }

    /// One line for the menu bar panel, or nil when nothing is in use.
    var summary: String? {
        let apps = use.microphone.sorted().formatted(.list(type: .and))
        switch (use.microphone.isEmpty, use.isCameraOn) {
        case (true, false): return nil
        case (true, true): return String(localized: "A camera is on")
        case (false, false): return String(localized: "Microphone used by \(apps)")
        case (false, true): return String(localized: "Camera on, microphone used by \(apps)")
        }
    }
}
