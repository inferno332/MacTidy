// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The casks Homebrew has on record, and the apps they installed.
public struct HomebrewRecord: Sendable {
    private let caskrooms: [URL]

    public init(caskrooms: [URL] = [URL(filePath: "/opt/homebrew/Caskroom"), URL(filePath: "/usr/local/Caskroom")]) {
        self.caskrooms = caskrooms
    }

    /// The cask of each app, by the app's path. Homebrew keeps a link to every app it installed.
    func casks() -> [String: String] {
        let files = FileManager.default
        func children(_ folder: String) -> [String] { ((try? files.contentsOfDirectory(atPath: folder)) ?? []).filter { !$0.hasPrefix(".") }.sorted() }
        var casks: [String: String] = [:]
        for room in caskrooms.map(\.path) {
            // An old name of a cask is a link to the new one.
            for cask in children(room) where (try? files.destinationOfSymbolicLink(atPath: room + "/" + cask)) == nil {
                for version in children(room + "/" + cask) {
                    for app in children(room + "/" + cask + "/" + version) where app.hasSuffix(".app") {
                        let link = room + "/" + cask + "/" + version + "/" + app
                        if let target = try? files.destinationOfSymbolicLink(atPath: link) { casks[target] = cask }
                    }
                }
            }
        }
        return casks
    }

    /// Those that Homebrew still lists although every app they installed is gone.
    /// A cask with an app still in place is left out: uninstalling it would delete that app.
    public func stale(_ casks: [String]) -> [String] {
        casks.filter { cask in caskrooms.contains { UpdateChecker.isAppGone(cask: $0.appending(path: cask)) } }
    }

    /// The command for the user to run. MacTidy does not run it, because it deletes files permanently.
    public static func uninstallCommand(_ casks: [String]) -> String? {
        let names = casks.filter { $0.wholeMatch(of: /[a-z0-9][a-z0-9@+._-]*/) != nil }
        return names.isEmpty ? nil : (["brew", "uninstall", "--cask", "--force"] + names).joined(separator: " ")
    }
}
