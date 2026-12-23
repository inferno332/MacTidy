// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

struct AppCommands: Commands {
    let tools: ToolsModel
    private var awake: KeepAwake { tools.awake }
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.page) private var page
    @FocusedValue(\.refresh) private var refresh
    @FocusedValue(\.trash) private var trash
    @FocusedValue(\.toggleScene) private var toggleScene
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Roly", action: showAbout)
            Button("Check for Updates…", action: Updater.shared.checkForUpdates)
                .disabled(!Updater.shared.canCheck)
        }
        CommandGroup(replacing: .help) {
            Button("System Report") { openWindow(id: SystemReportView.windowID) }
            if let page = URL(string: "https://github.com/inferno332/Roly") { Link("Roly on GitHub", destination: page) }
        }
        CommandGroup(after: .textEditing) {
            Button("Find", action: SearchField.focus).keyboardShortcut("f")
        }
        CommandGroup(before: .sidebar) {
            ForEach(Page.allCases) { item in
                Button(item.title) { show(item) }.keyboardShortcut(item.shortcut)
            }
            Divider()
            Button("Previous Page") { step(-1) }.keyboardShortcut(.tab, modifiers: [.control, .shift]).disabled(page == nil)
            Button("Next Page") { step(1) }.keyboardShortcut(.tab, modifiers: .control).disabled(page == nil)
            Divider()
            Button(toggleScene?.title ?? String(localized: "Show Studio Scene")) { toggleScene?.run() }
                .keyboardShortcut("\\")
                .disabled(toggleScene?.isEnabled != true)
            Toggle("Hide Artwork", isOn: $hidesArtwork).keyboardShortcut("\\", modifiers: [.command, .shift])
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
            Toggle("Hide Desktop Icons", isOn: Binding(get: { tools.hidesDesktop }, set: { _ in DesktopIcons.toggle(tools) }))
        }
    }

    /// With the window closed, a page item opens it on that page.
    private func show(_ item: Page) {
        if let page { page.wrappedValue = item } else { PageRequest.shared.show(item) }
    }

    private func step(_ offset: Int) {
        guard let page, let index = Page.allCases.firstIndex(of: page.wrappedValue) else { return }
        let count = Page.allCases.count
        page.wrappedValue = Page.allCases[(index + offset + count) % count]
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
