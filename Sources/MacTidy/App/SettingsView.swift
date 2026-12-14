// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import ServiceManagement
import SwiftUI
import TidyCore

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label("General", systemImage: "gearshape") }
            ProtectedSettings().tabItem { Label("Always Skip", systemImage: "hand.raised") }
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct GeneralSettings: View {
    @AppStorage("showMenuBar") private var showMenuBar = true
    @AppStorage(MenuBarContent.key) private var menuBarContent = MenuBarContent.both
    @AppStorage("sessionDays") private var sessionDays = 60
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage(DiskNotifier.enabledKey) private var notifiesDisk = false
    @State private var isAskingPermission = false
    @State private var isDenied = false

    var body: some View {
        Form {
            Section {
                Toggle("Show in the menu bar", isOn: $showMenuBar).controlSize(.mini)
                Picker("Next to the icon", selection: $menuBarContent) {
                    ForEach(MenuBarContent.allCases) { Text($0.title) }
                }
                .disabled(!showMenuBar)
                Toggle("Open MacTidy at login", isOn: Binding(get: { opensAtLogin }, set: { setLogin($0) })).controlSize(.mini)
            } footer: {
                if let loginError { Text(loginError) }
            }
            Section {
                Toggle("Tell me when the disk is almost full", isOn: Binding(get: { notifiesDisk || isAskingPermission }, set: { setNotifies($0) }))
                    .controlSize(.mini).disabled(isAskingPermission)
            } footer: {
                Text(isDenied ? "macOS does not allow MacTidy to send notifications. Allow them in System Settings > Notifications, then turn this on again."
                     : "At most once a day, while MacTidy is open.")
            }
            Section("Clean Up") {
                Picker("AI sessions are old after", selection: $sessionDays) {
                    ForEach([30, 60, 90, 180], id: \.self) { Text("\($0) days") }
                }
            }
            Section {
                LabeledContent("Full Disk Access") {
                    Link("Open System Settings", destination: URL(
                        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
                }
            } footer: {
                Text("Only needed when a cache cannot be moved because macOS protects its location.")
            }
            Section("Credits") { Text(Credit.text).foregroundStyle(.secondary) }
        }
        .formStyle(.grouped)
        // The user can also change this in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            opensAtLogin = SMAppService.mainApp.status == .enabled
            Task { await checkPermission() }
        }
    }

    private func setNotifies(_ isOn: Bool) {
        isDenied = false
        guard isOn else { notifiesDisk = false; return }
        isAskingPermission = true
        Task {
            let isAllowed = await DiskNotifier.requestPermission()
            notifiesDisk = isAllowed
            isDenied = !isAllowed
            isAskingPermission = false
        }
    }

    /// The user may have taken the permission back in System Settings.
    private func checkPermission() async {
        guard notifiesDisk, !isAskingPermission, await !DiskNotifier.isAllowed() else { return }
        notifiesDisk = false
        isDenied = true
    }

    private func setLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct ProtectedSettings: View {
    @State private var paths: [String] = []
    @State private var error: String?
    private let store = ProtectedPaths()

    var body: some View {
        Form {
            Section {
                if paths.isEmpty { Text("Nothing here yet.").foregroundStyle(.secondary) }
                ForEach(paths, id: \.self) { path in
                    LabeledContent {
                        Button("Remove from List", systemImage: "minus.circle") { save(store.load().filter { $0 != path }) }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    } label: {
                        Text((path as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
                    }
                    .help(path)
                }
                Button("Add Folder or File…", action: add)
            } footer: {
                Text(error ?? String(localized: "MacTidy never moves these items, even if you select them by mistake."))
            }
        }
        .formStyle(.grouped)
        .frame(minHeight: 220)
        .onAppear { paths = store.load() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in paths = store.load() }
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Add")
        guard panel.runModal() == .OK else { return }
        // The Clean Up page can add to the list while this window is open.
        save(store.load() + panel.urls.map(\.path))
    }

    private func save(_ new: [String]) {
        do {
            try store.save(new)
            error = nil
        } catch { self.error = error.localizedDescription }
        paths = store.load()
    }
}
