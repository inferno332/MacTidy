// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import ServiceManagement
import SwiftUI
import RolyCore

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label("General", systemImage: "gearshape") }
            NotificationSettings().tabItem { Label("Notifications", systemImage: "bell.badge") }
            Form { ShortcutSettings() }.formStyle(.grouped)
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
            AlwaysSkipSettings().tabItem { Label("Always Skip", systemImage: "hand.raised") }
        }
        // Longer tabs scroll, so the window fits a small screen.
        .frame(width: 520)
        .frame(maxHeight: 640)
        .fixedSize(horizontal: false, vertical: true)
        .scrollContentBackground(.hidden)
        .cottonSheetBackground()
    }
}

private struct GeneralSettings: View {
    @AppStorage(MenuBarItem.shownKey) private var showMenuBar = true
    @AppStorage(WindowWatcher.hidesDockKey) private var hidesDock = false
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false
    @AppStorage(Temperature.fahrenheitKey) private var usesFahrenheit = false
    @AppStorage(SessionAge.daysKey) private var sessionDays = 60
    /// Turned off here or in Clean Up.
    @AppStorage(SessionAge.hiddenKey) private var hidesSessions = false
    @State private var login = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var access = AccessModel()

    var body: some View {
        Form {
            Section {
                Toggle("Show in the menu bar", isOn: $showMenuBar)
                Toggle("Hide the Dock icon when the window is closed", isOn: $hidesDock).disabled(!showMenuBar)
                Toggle("Open Roly at login", isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: { setLogin($0) }))
                if login == .requiresApproval {
                    LabeledContent("Needs your approval in System Settings") {
                        Button("Open System Settings", action: SMAppService.openSystemSettingsLoginItems)
                    }
                }
            } footer: {
                Text(loginError ?? (showMenuBar ? String(localized: "At login only the menu bar item appears, without the window.")
                    : String(localized: "Turn on the menu bar item to hide the Dock icon.")))
            }
            MenuBarSettings().disabled(!showMenuBar)
            UpdateSettings()
            Section {
                Toggle("Hide artwork", isOn: $hidesArtwork)
            } footer: {
                Text("Gives the whole window to lists and readings.")
            }
            Section {
                Picker("Temperature", selection: $usesFahrenheit) {
                    Text(verbatim: "°C").tag(false)
                    Text(verbatim: "°F").tag(true)
                }
            } footer: {
                Text("Roly uses your Mac's language. To give it another one, open System Settings > General > Language & Region > Applications.")
            }
            Section {
                Picker("AI sessions are old after", selection: Binding<Int?>(get: { hidesSessions ? nil : sessionDays }, set: { SessionAge.saved = $0 })) {
                    ForEach(SessionAgeMenu.choices, id: \.self) { Text("\($0) days").tag(Int?.some($0)) }
                    Divider()
                    Text("Off").tag(Int?.none)
                }
            } header: {
                Text("Clean Up")
            } footer: {
                Text("Used from the next scan.")
            }
            ProjectFoldersSection()
            Section {
                LabeledContent("Full Disk Access") {
                    HStack {
                        Text(access.status.title).foregroundStyle(.secondary)
                        Link("Open System Settings", destination: FullDiskAccess.settingsURL)
                    }
                }
            } footer: {
                Text(access.status.consequence)
            }
            Section("Credits") { Text(Credit.text).foregroundStyle(.secondary) }
        }
        .formStyle(.grouped)
        // The user can also change this in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            login = SMAppService.mainApp.status
            access.refresh()
        }
    }

    private func setLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        login = SMAppService.mainApp.status
    }
}

extension FullDiskAccess.Status {
    var title: String {
        switch self {
        case .granted: String(localized: "Allowed")
        case .denied: String(localized: "Not allowed")
        case .unknown: String(localized: "Cannot tell")
        }
    }

    var consequence: String {
        switch self {
        case .granted: String(localized: "Roly can read protected folders and move their caches.")
        case .denied: String(localized: "Some folders cannot be read and some caches cannot be moved, because macOS protects them.")
        case .unknown: String(localized: "Roly could not check. Allow it only if some items cannot be read or moved.")
        }
    }
}
