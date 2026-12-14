// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

struct AppCommands: Commands {
    let awake: KeepAwake
    @FocusedValue(\.page) private var page
    @FocusedValue(\.refresh) private var refresh
    @FocusedValue(\.trash) private var trash

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About MacTidy", action: showAbout)
        }
        SidebarCommands()
        ToolbarCommands()
        CommandGroup(before: .sidebar) {
            ForEach(Page.allCases) { item in
                Button(item.title) { page?.wrappedValue = item }
                    .keyboardShortcut(item.shortcut)
                    .disabled(page == nil)
            }
            Divider()
        }
        CommandMenu("Actions") {
            Button(refresh?.title ?? String(localized: "Refresh")) { refresh?.run() }
                .keyboardShortcut("r")
                .disabled(refresh?.isEnabled != true)
            Button("Move to Trash…") { trash?.run() }
                .keyboardShortcut(.delete)
                .disabled(trash?.isEnabled != true)
            Divider()
            Toggle("Keep Mac Awake", isOn: Binding(get: { awake.isOn }, set: { $0 ? awake.start(minutes: nil) : awake.stop() }))
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Clean Screen") { CleanScreen.shared.start() }
        }
    }

    private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(
                string: Credit.text,
                attributes: [.font: NSFont.preferredFont(forTextStyle: .callout), .foregroundColor: NSColor.labelColor]),
        ])
        NSApp.activate()
    }
}
