// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Lets code outside the window, such as the menu bar item or a notification,
/// bring the window up on a page.
@MainActor @Observable
final class PageRequest {
    static let shared = PageRequest()
    /// Set until the window has switched to it.
    var page: Page?
    /// Filled in by the window, so both can be opened after it was closed.
    @ObservationIgnored var showWindow: (() -> Void)?
    @ObservationIgnored var openSettings: (() -> Void)?

    /// Without a page the window stays on the one it showed last.
    func show(_ page: Page? = nil) {
        self.page = page
        WindowWatcher.shared.prepareToOpen()
        // Until the window has opened once, only macOS can open it, as a click on the Dock icon does.
        if let showWindow { showWindow() } else { NSWorkspace.shared.open(Bundle.main.bundleURL) }
        NSApp.activate()
    }

    func showSettings() {
        guard let openSettings else { return show() }
        WindowWatcher.shared.prepareToOpen()
        openSettings()
        NSApp.activate()
    }
}
