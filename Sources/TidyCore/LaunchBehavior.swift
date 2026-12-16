// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// When launchd starts a job, read from its plist.
public struct LaunchBehavior: Equatable, Sendable {
    public var runsAtLoad = false
    /// Seconds between runs.
    public var interval: Int?
    /// Starts when one of these files or folders changes.
    public var watchedPaths: [String] = []
    public var runsOnSchedule = false
    /// launchd starts it again whenever it stops, or while its conditions hold.
    public var keepsAlive = false
    public var arguments: [String] = []

    public var isOnDemand: Bool {
        !runsAtLoad && !keepsAlive && !runsOnSchedule && interval == nil && watchedPaths.isEmpty
    }

    /// The command with secret-looking values hidden, safe to show and copy.
    public var command: String { CommandLineRedaction.redact(arguments).joined(separator: " ") }

    init() {}

    init(_ plist: [String: Any]) {
        runsAtLoad = plist["RunAtLoad"] as? Bool == true
        interval = plist["StartInterval"] as? Int
        watchedPaths = (plist["WatchPaths"] as? [String] ?? []) + (plist["QueueDirectories"] as? [String] ?? [])
        runsOnSchedule = plist["StartCalendarInterval"] != nil
        keepsAlive = plist["KeepAlive"] as? Bool ?? (plist["KeepAlive"] is [String: Any])
        arguments = plist["ProgramArguments"] as? [String] ?? (plist["Program"] as? String).map { [$0] } ?? []
    }
}

/// Startup items of one app or vendor, shown together.
public struct StartupGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let items: [StartupItem]

    /// Groups by app, else by the first two parts of the label. Keeps the order of the first item of each group.
    public static func group(_ items: [StartupItem]) -> [StartupGroup] {
        var order: [String] = []
        var byKey: [String: [StartupItem]] = [:]
        for item in items {
            let key = item.groupKey
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(item)
        }
        return order.map { key in
            let members = byKey[key] ?? []
            return StartupGroup(id: key, name: members.count > 1 ? members[0].groupName : members[0].displayName, items: members)
        }
    }
}
