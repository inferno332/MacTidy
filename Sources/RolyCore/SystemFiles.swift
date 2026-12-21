// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Finds files an app left in `/Library`, only to show them. They need an
/// administrator, so the result is a list of paths and never a removal request.
public struct SystemFiles: Sendable {
    private let library: URL
    public init(library: URL = URL(filePath: "/Library")) { self.library = library }

    /// Matches the app's identifier, and those of the helpers it declares, exactly. Also finds
    /// background jobs that start a program inside the app, whatever their name.
    public func paths(of app: InstalledApp) -> [String] {
        let named = ([app.bundleID] + helpers(of: app)).filter(Self.isSearched).flatMap { id in
            ["Application Support/\(id)", "LaunchAgents/\(id).plist", "LaunchDaemons/\(id).plist",
             "PrivilegedHelperTools/\(id)", "Preferences/\(id).plist"]
        }
        .map { library.appending(path: $0).path }
        .filter(FileManager.default.fileExists)
        return named + jobs(of: app).filter { !named.contains($0) }
    }

    private func jobs(of app: InstalledApp) -> [String] {
        ["LaunchAgents", "LaunchDaemons"].flatMap { folder in
            let files = (try? FileManager.default.contentsOfDirectory(atPath: library.appending(path: folder).path)) ?? []
            return files.filter { $0.hasSuffix(".plist") }.sorted().map { library.appending(path: "\(folder)/\($0)") }
        }
        .filter { StartupManager.read($0, scope: .system, overrides: [:])?.program.hasPrefix(app.url.path + "/") == true }
        .map(\.path)
    }

    private static func isSearched(_ id: String) -> Bool {
        InstalledApp.isIdentifier(id) && !id.lowercased().hasPrefix("com.apple.")
    }

    private func helpers(of app: InstalledApp) -> [String] {
        guard let data = try? Data(contentsOf: app.url.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return [] }
        return (info["SMPrivilegedExecutables"] as? [String: Any] ?? [:]).keys.filter { $0 != app.bundleID }.sorted()
    }
}
