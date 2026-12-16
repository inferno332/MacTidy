// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Hides or shows the desktop icons from a menu. It asks first only when Finder has to restart.
@MainActor
enum DesktopIcons {
    static func toggle(_ tools: ToolsModel) {
        // Another app may have changed the setting.
        tools.refresh()
        let isHidden = tools.hidesDesktop
        guard isHidden, tools.hidesDesktopWithFinder else {
            Task { await tools.setDesktopHidden(!isHidden) }
            return
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Show desktop icons again?")
        alert.informativeText = String(localized: "Finder will restart and its open windows will close.")
        alert.addButton(withTitle: String(localized: "Show"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task { await tools.setDesktopHidden(false) }
    }
}
