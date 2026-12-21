// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Puts the cursor in the active page's inline search field (or any fallback NSSearchField).
@MainActor
enum SearchField {
    static let focusNotification = Notification.Name("MacTidyFocusSearch")

    static func focus() {
        NotificationCenter.default.post(name: focusNotification, object: nil)
        guard let window = NSApp.mainWindow else { return }
        if let item = window.toolbar?.visibleItems?.lazy.compactMap({ $0 as? NSSearchToolbarItem }).first {
            item.beginSearchInteraction()
        } else if let field = window.contentView?.superview.flatMap(find) {
            window.makeFirstResponder(field)
        }
    }

    private static func find(in view: NSView) -> NSSearchField? {
        view as? NSSearchField ?? view.subviews.lazy.compactMap(find).first
    }
}
