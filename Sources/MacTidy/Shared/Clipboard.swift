// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit

enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
