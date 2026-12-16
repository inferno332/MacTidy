// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

/// Puts the cursor in the search field of the front window. SwiftUI has no
/// call for this before macOS 15.
@MainActor
enum SearchField {
    static func focus() {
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
