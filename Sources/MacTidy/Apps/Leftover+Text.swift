// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

extension LibraryKind {
    var title: String {
        switch self {
        case .cache: String(localized: "Cache")
        case .websiteData: String(localized: "Website data")
        case .log: String(localized: "Logs")
        case .settings: String(localized: "Settings")
        case .windowState: String(localized: "Window state")
        case .supportFiles: String(localized: "Support files")
        case .container: String(localized: "Container")
        case .sharedContainer: String(localized: "Shared container")
        case .scripts: String(localized: "Scripts")
        case .startupItem: String(localized: "Startup item")
        case .helperTool: String(localized: "Helper tool")
        }
    }
}

extension Leftover.Reason {
    var text: String {
        switch self {
        case .identifier: String(localized: "named after the app's identifier")
        case .backgroundJob: String(localized: "starts a program inside the app")
        case .name: String(localized: "has the same name as the app")
        case .relatedIdentifier: String(localized: "its name contains the app's identifier")
        case .otherCopy: String(localized: "another installed copy uses it too")
        }
    }
}

extension Leftover {
    /// What it is and why it is listed, such as "Cache · named after the app's identifier".
    var summary: String { [kind?.title, reason.text].compactMap(\.self).joined(separator: " · ") }
}
