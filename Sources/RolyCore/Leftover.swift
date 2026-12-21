// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct Leftover: Identifiable, Equatable, Sendable {
    /// Why the data is taken to belong to the app.
    public enum Reason: Equatable, Sendable {
        case identifier, backgroundJob
        /// Guesses, which the user has to confirm.
        case name, relatedIdentifier, otherCopy
    }

    public let path: String
    public let size: Int64
    public let reason: Reason
    /// Set when the data may be hard to replace, so it is not ticked at first.
    public var caution: DataCaution?
    public var id: String { path }
    /// True when the location is named after the app's own identifier.
    public var isCertain: Bool { reason == .identifier || reason == .backgroundJob }
    /// Ticked without asking. Sensitive and very large data waits for the user.
    public var startsTicked: Bool { isCertain && caution == nil }
    public var kind: LibraryKind? { LibraryKind(path: path) }
}

/// What an item is, told by the Library folder that holds it.
public enum LibraryKind: Equatable, Sendable {
    case cache, websiteData, log, settings, windowState, supportFiles, container, sharedContainer, scripts, startupItem, helperTool

    public init?(path: String) {
        let folder = ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent
        switch folder {
        case "Caches": self = .cache
        case "HTTPStorages", "WebKit": self = .websiteData
        case "Logs": self = .log
        case "Preferences": self = .settings
        case "Saved Application State": self = .windowState
        case "Application Support": self = .supportFiles
        case "Containers": self = .container
        case "Group Containers": self = .sharedContainer
        case "Application Scripts": self = .scripts
        case "LaunchAgents", "LaunchDaemons": self = .startupItem
        case "PrivilegedHelperTools": self = .helperTool
        default: return nil
        }
    }
}

/// What was looked for, and why nothing was when the app is not searched.
public struct LeftoverSearch: Equatable, Sendable {
    public enum Skipped: Equatable, Sendable { case appleApp, noIdentifier }

    public let items: [Leftover]
    public let skipped: Skipped?
}
