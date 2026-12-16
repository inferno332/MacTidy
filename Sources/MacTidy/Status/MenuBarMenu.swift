// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

/// The menu a right click on the menu bar item opens: every page and the quick tools.
@MainActor
enum MenuBarMenu {
    static func make(tools: ToolsModel) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ActionItem(String(localized: "Open MacTidy")) { PageRequest.shared.show() })
        menu.addItem(.separator())
        for page in Page.allCases {
            menu.addItem(ActionItem(page.title, symbol: page.symbol) { PageRequest.shared.show(page) })
        }
        menu.addItem(.separator())
        menu.addItem(awakeItem(tools.awake))
        menu.addItem(ActionItem(String(localized: "Clean Screen")) { CleanScreen.shared.start() })
        menu.addItem(ActionItem(String(localized: "Hide Desktop Icons"), isOn: tools.hidesDesktop) { DesktopIcons.toggle(tools) })
        for drive in tools.drives {
            menu.addItem(ActionItem(String(localized: "Eject \(drive.name)")) { eject(drive, tools) })
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem(String(localized: "Settings…")) { PageRequest.shared.showSettings() })
        menu.addItem(ActionItem(String(localized: "Quit MacTidy")) { NSApp.terminate(nil) })
        return menu
    }

    private static func awakeItem(_ awake: KeepAwake) -> NSMenuItem {
        let title = String(localized: "Keep Mac Awake")
        if awake.isOn { return ActionItem(title, isOn: true) { awake.stop() } }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu()
        for minutes in AwakeMenu.lengths {
            menu.addItem(ActionItem(AwakeMenu.title(minutes: minutes)) { awake.start(minutes: minutes) })
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem(String(localized: "Until I Turn It Off")) { awake.start(minutes: nil) })
        item.submenu = menu
        return item
    }

    private static func eject(_ drive: MountedDrive, _ tools: ToolsModel) {
        Task {
            await tools.eject(drive)
            guard let error = tools.error else { return }
            let alert = NSAlert()
            alert.messageText = error
            NSApp.activate()
            alert.runModal()
        }
    }
}

/// A menu item that runs a closure.
private final class ActionItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, symbol: String? = nil, isOn: Bool = false, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(choose), keyEquivalent: "")
        target = self
        state = isOn ? .on : .off
        image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError() }

    @objc private func choose() { run() }
}
