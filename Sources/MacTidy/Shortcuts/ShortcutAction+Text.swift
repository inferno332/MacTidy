// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

extension ShortcutAction {
    var title: String {
        switch self {
        case .openWindow: String(localized: "Open MacTidy")
        case .keepAwake: String(localized: "Keep Mac Awake")
        case .cleanScreen: String(localized: "Clean Screen")
        }
    }
}
