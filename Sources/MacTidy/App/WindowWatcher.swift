// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Follows the app's ordinary windows: hides the Dock icon once the last one
/// closes, and closes the one that opens by itself at login.
@MainActor
final class WindowWatcher: NSObject {
    static let shared = WindowWatcher()
    static let hidesDockKey = "hidesDockIcon"
    private var keepsClosed = false

    private override init() { super.init() }

    func start(keepsClosed: Bool) {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(becameMain), name: NSWindow.didBecomeMainNotification, object: nil)
        center.addObserver(self, selector: #selector(willClose), name: NSWindow.willCloseNotification, object: nil)
        center.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { WindowWatcher.shared.settingsChanged() }
        }
        guard keepsClosed else { return }
        self.keepsClosed = true
        center.addObserver(self, selector: #selector(appeared), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        NSApp.windows.forEach(closeAtLogin)
        // Later windows were opened by the user.
        Task {
            try? await Task.sleep(for: .seconds(5))
            endLogin()
            hideDockIfUnused()
        }
    }

    /// Call before opening a window, so the app has its menus when the window comes up.
    func prepareToOpen() {
        endLogin()
        showDock()
    }

    private func endLogin() {
        keepsClosed = false
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
    }

    @objc private func appeared(_ notification: Notification) {
        if let window = notification.object as? NSWindow { closeAtLogin(window) }
    }

    private func closeAtLogin(_ window: NSWindow) {
        guard keepsClosed, Self.isOrdinary(window), window.isVisible else { return }
        window.close()
    }

    @objc private func becameMain(_ notification: Notification) {
        if let window = notification.object as? NSWindow, Self.isOrdinary(window), !keepsClosed { showDock() }
    }

    /// The window is still on screen when this arrives.
    @objc private func willClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, Self.isOrdinary(window) else { return }
        Task { hideDockIfUnused() }
    }

    /// Without the menu bar item, the Dock icon is the only way back in.
    private var mayHideDock: Bool { UserDefaults.standard.bool(forKey: Self.hidesDockKey) && MenuBarItem.isShown }

    private func settingsChanged() { if !mayHideDock { showDock() } }

    private func showDock() { if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) } }

    private func hideDockIfUnused() {
        // The windows of a hidden app do not count as visible.
        let isUsed = NSApp.isHidden || NSApp.windows.contains { Self.isOrdinary($0) && ($0.isVisible || $0.isMiniaturized) }
        if mayHideDock && !isUsed { NSApp.setActivationPolicy(.accessory) }
    }

    private static func isOrdinary(_ window: NSWindow) -> Bool { window.canBecomeMain && !(window is NSPanel) }
}
