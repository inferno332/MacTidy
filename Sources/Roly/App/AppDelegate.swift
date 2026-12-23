// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import CoreServices
import RolyCore

/// Owns what outlives the window: the live values, the tools and the menu bar item.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let history: HistoryStore
    let live = LiveModel()
    let tools: ToolsModel
    let capture = CaptureModel()
    private let accessories = AccessoryWatch()
    private(set) lazy var removedApps = RemovedAppsModel(history: history)
    private var menuBar: MenuBarItem?

    override init() {
        AppSupport.migrateLegacyIfNeeded()
        history = HistoryStore()
        tools = ToolsModel()
        super.init()
    }

    func applicationDidFinishLaunching(_: Notification) {
        menuBar = MenuBarItem(live: live, tools: tools, history: history, capture: capture)
        accessories.applySetting()
        Notifier.shared.onClick(.diskFull) { _, _ in PageRequest.shared.show(.clean) }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [capture, removedApps, accessories] _ in
            MainActor.assumeIsolated {
                capture.applySetting()
                accessories.applySetting()
                removedApps.applySetting()
            }
        }
        WindowWatcher.shared.start(keepsClosed: MenuBarItem.isShown && Self.isLoginStart)
        HotKeyCenter.shared.start(handlers: [
            .openWindow: { PageRequest.shared.show() },
            .keepAwake: { [tools] in if tools.awake.isOn { tools.awake.stop() } else { tools.awake.start(minutes: nil) } },
            .cleanScreen: { CleanScreen.shared.start() },
        ])
    }

    /// A single-window app would quit with its window, and the menu bar item with it.
    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { false }

    private var quitsWhenDone = false

    /// Quitting ends a running Homebrew update halfway, and leaves files of an app behind that is being uninstalled.
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        guard let title = OperationGate.shared.current else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = String(localized: "Roly is still working")
        alert.informativeText = String(localized: "“\(title)” is not done yet. Stopping it now can leave it half finished.")
        alert.addButton(withTitle: String(localized: "Quit When Done"))
        alert.addButton(withTitle: String(localized: "Cancel")).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: String(localized: "Quit Now")).hasDestructiveAction = true
        app.activate()
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            guard !quitsWhenDone else { return .terminateCancel }
            quitsWhenDone = true
            Task {
                await OperationGate.shared.waitUntilIdle()
                // Cancel, chosen in the meantime, keeps Roly open.
                if quitsWhenDone { app.terminate(nil) }
            }
            return .terminateCancel
        case .alertThirdButtonReturn: return .terminateNow
        default:
            quitsWhenDone = false
            return .terminateCancel
        }
    }

    /// macOS marks the open event when it starts the app as a login item.
    private static var isLoginStart: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}
