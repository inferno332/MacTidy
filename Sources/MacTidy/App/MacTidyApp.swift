// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

@main
struct MacTidyApp: App {
    @State private var history = HistoryStore()
    @State private var live = LiveModel()
    @State private var tools = ToolsModel()
    @AppStorage("showMenuBar") private var showMenuBar = true

    var body: some Scene {
        Window("MacTidy", id: "main") {
            RootView()
                .frame(minWidth: 1080, minHeight: 700)
                .environment(tools)
                .environment(history)
                .environment(live)
        }
        .defaultSize(width: 1240, height: 800)
        .commands { AppCommands(awake: tools.awake) }

        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarView().environment(live).environment(tools)
        } label: {
            MenuBarLabel().environment(live)
        }
        .menuBarExtraStyle(.window)

        Settings { SettingsView() }
            .windowResizability(.contentSize)
    }
}
