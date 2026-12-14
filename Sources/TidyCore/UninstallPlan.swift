// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What happens when several apps are uninstalled at once. It decides which
/// apps and which data may move; it moves nothing itself.
public struct UninstallPlan: Equatable, Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let app: InstalledApp
        public let size: Int64
        /// Certain data only: nobody reviews guesses for many apps at once.
        public let leftovers: [Leftover]
        public let isRunning: Bool
        public var id: InstalledApp.ID { app.id }

        public init(app: InstalledApp, size: Int64, leftovers: [Leftover], isRunning: Bool) {
            self.app = app
            self.size = size
            self.leftovers = leftovers.filter(\.isCertain)
            self.isRunning = isRunning
        }
    }

    public let entries: [Entry]
    private let chosen: Set<Leftover.ID>

    public init(entries: [Entry], chosen: Set<Leftover.ID>) {
        self.entries = entries
        self.chosen = chosen
    }

    /// Moving the files of an open app can lose its unsaved work.
    public var removable: [Entry] { entries.filter { !$0.isRunning } }
    public var skipped: [Entry] { entries.filter(\.isRunning) }
    public var count: Int { removable.count + expectedData.count }
    public var size: Int64 { (removable.map(\.size) + expectedData.map(\.size)).reduce(0, +) }

    private var expectedData: [Leftover] { data(afterMoving: Set(removable.map(\.id))).flatMap(\.items) }

    /// The data to move once the apps in `moved` are gone. Data that an app
    /// still in place also uses is kept, and no path is listed twice.
    public func data(afterMoving moved: Set<InstalledApp.ID>) -> [(app: InstalledApp, items: [Leftover])] {
        var taken = Set(entries.filter { !moved.contains($0.id) }.flatMap(\.leftovers).map(\.id))
        return entries.filter { moved.contains($0.id) }.compactMap { entry in
            let items = entry.leftovers.filter { chosen.contains($0.id) && taken.insert($0.id).inserted }
            return items.isEmpty ? nil : (entry.app, items)
        }
    }
}
