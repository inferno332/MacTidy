// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Every notification MacTidy can send. All start off.
struct NotificationSettings: View {
    var body: some View {
        Form {
            NotificationToggle(title: String(localized: "Tell me when the disk is almost full"), key: LiveModel.tellsDiskFullKey,
                               note: String(localized: "Tells you once when less than 10% and 30 GB are left."))
            NotificationToggle(title: String(localized: "Tell me when a removed app leaves data behind"), key: RemovedAppsModel.enabledKey,
                               note: String(localized: "For apps you drag to the Trash yourself. Nothing is moved until you choose it."))
            NotificationToggle(title: String(localized: "Tell me when an app uses the microphone or a camera"), key: CaptureModel.enabledKey,
                               note: String(localized: "macOS names the app for the microphone only. MacTidy never records anything."))
            MutedApps()
            NotificationToggle(title: String(localized: "Tell me when an accessory is low on battery"), key: AccessoryWatch.enabledKey,
                               note: String(localized: "Once at 20%, for keyboards, mice and trackpads that report their charge."))
            NotificationToggle(title: String(localized: "Tell me when a scan or an update is done"), key: Notifier.tellsFinishedKey,
                               note: String(localized: "Only while you work in another app."))
            Section {} footer: { Text("Notifications work while MacTidy is open. The menu bar item is enough.") }
        }
        .formStyle(.grouped)
    }
}

/// A switch that turns itself off when macOS does not allow notifications.
private struct NotificationToggle: View {
    let title: String
    let note: String
    @AppStorage private var isOn: Bool
    @State private var isAsking = false
    @State private var isDenied = false

    init(title: String, key: String, note: String) {
        (self.title, self.note) = (title, note)
        _isOn = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        Section {
            Toggle(title, isOn: Binding(get: { isOn || isAsking }, set: { set($0) })).controlSize(.mini).disabled(isAsking)
        } footer: {
            Text(isDenied ? String(localized: "macOS does not allow MacTidy to send notifications. Allow them in System Settings > Notifications, then turn this on again.") : note)
        }
        // The user may have taken the permission back in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in Task { await checkPermission() } }
    }

    private func set(_ wanted: Bool) {
        isDenied = false
        guard wanted else { isOn = false; return }
        isAsking = true
        Task {
            isOn = await Notifier.requestPermission()
            isDenied = !isOn
            isAsking = false
        }
    }

    private func checkPermission() async {
        guard isOn, !isAsking, await !Notifier.isAllowed() else { return }
        isOn = false
        isDenied = true
    }
}

/// Apps whose microphone notifications were muted from the notification itself.
private struct MutedApps: View {
    @AppStorage(CaptureModel.mutedKey) private var muted = ""

    var body: some View {
        let names = CaptureModel.names(muted)
        if !names.isEmpty {
            Section("Muted Apps") {
                ForEach(names.sorted(), id: \.self) { name in
                    LabeledContent(name) { Button("Unmute") { muted = CaptureModel.text(names.subtracting([name])) } }
                }
            }
        }
    }
}
