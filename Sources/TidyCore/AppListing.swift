// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum AppOrder: String, CaseIterable, Identifiable, Sendable {
    case name, size, lastUsed, installed
    public var id: Self { self }
}

public enum AppFilter: String, CaseIterable, Identifiable, Sendable {
    case all, unused, openNow, homebrew, appStore, otherDisks, elsewhere
    public var id: Self { self }

    /// "Unused" keeps apps whose last use is unknown: that is no sign of use.
    public func matches(_ app: InstalledApp, isRunning: Bool) -> Bool {
        switch self {
        case .all: true
        case .unused: app.usage(isRunning: isRunning) != .recent
        case .openNow: isRunning
        case .homebrew: app.isHomebrew
        case .appStore: app.isAppStore
        case .otherDisks: app.isExternal
        case .elsewhere: app.isElsewhere
        }
    }
}

public enum AppListing {
    /// Ascending means A to Z, smallest first and oldest first. Apps with no
    /// date or size come last whichever way the list runs.
    public static func sorted(
        _ apps: [InstalledApp], by order: AppOrder, ascending: Bool, size: (InstalledApp) -> Int64?
    ) -> [InstalledApp] {
        switch order {
        case .name:
            apps.sorted {
                let result = $0.displayName.localizedStandardCompare($1.displayName)
                return result == (ascending ? .orderedAscending : .orderedDescending)
            }
        case .size: ordered(apps, ascending, key: size)
        case .lastUsed: ordered(apps, ascending, key: \.lastSeenDate)
        case .installed: ordered(apps, ascending, key: \.installed)
        }
    }

    private static func ordered<Key: Comparable>(_ apps: [InstalledApp], _ ascending: Bool, key: (InstalledApp) -> Key?) -> [InstalledApp] {
        let keyed = apps.compactMap { app in key(app).map { (app, $0) } }
        let sorted = keyed.sorted { ascending ? $0.1 < $1.1 : $0.1 > $1.1 }.map(\.0)
        return sorted + apps.filter { key($0) == nil }
    }
}
