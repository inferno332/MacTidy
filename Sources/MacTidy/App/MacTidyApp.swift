// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

@main
struct MacTidyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    init() {
        Notifier.shared.install()
        _ = Updater.shared
    }

    var body: some Scene {
        Window("MacTidy", id: "main") {
            RootView()
                .frame(minWidth: 1080, minHeight: 700)
                .environment(delegate.tools)
                .environment(delegate.history)
                .environment(delegate.live)
                .environment(delegate.removedApps)
                .tint(.brand)
        }
        .defaultSize(width: 1240, height: 800)
        .windowStyle(.hiddenTitleBar)
        .commands { AppCommands(tools: delegate.tools) }

        Window("System Report", id: SystemReportView.windowID) { SystemReportView().environment(delegate.live).tint(.brand) }
            .windowResizability(.contentSize)

        Settings { SettingsView().tint(.brand) }
            .windowResizability(.contentSize)
    }
}
