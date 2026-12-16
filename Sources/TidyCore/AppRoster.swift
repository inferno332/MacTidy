// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The apps that were installed at the last look, to tell which ones are gone.
public struct AppRoster: Sendable {
    private var known: [InstalledApp]
    public init(_ apps: [InstalledApp]) { known = apps }

    /// Takes what is installed now and returns the apps that are gone. An app that only moved, or that
    /// has another copy, is not gone, and neither is one on a disk that was unplugged.
    public mutating func update(to now: [InstalledApp]) -> [InstalledApp] {
        // No apps at all means the folders could not be read.
        guard !now.isEmpty else { return [] }
        let installed = Set(now.map { $0.bundleID.lowercased() })
        defer { known = now }
        return known.filter { !$0.isExternal && !installed.contains($0.bundleID.lowercased()) }
    }
}
