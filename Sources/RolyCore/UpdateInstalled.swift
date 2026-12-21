// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension UpdateChecker {
    /// True when this Mac already has the new version, because the app updated itself or the user
    /// ran `brew upgrade`. Also true when the app was removed since the check.
    public static func isSettled(_ update: AppUpdate, homebrew: [URL] = [URL(filePath: "/opt/homebrew"), URL(filePath: "/usr/local")]) -> Bool {
        if case let .homebrew(name, isCask) = update.source, homebrew.contains(where: { prefix in
            let folder = prefix.appending(path: isCask ? "Caskroom" : "Cellar").appending(path: name)
            let versions = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            // A formula may add a revision after "_", a cask a build after ",".
            return versions.contains { $0 == update.latest || $0.hasPrefix(update.latest + "_") || $0.hasPrefix(update.latest + ",") }
        }) { return update.current != update.latest }
        guard let app = update.app else { return false }
        guard FileManager.default.fileExists(atPath: app.path) else { return true }
        // Read from the file: Bundle would keep the version it saw first.
        guard let data = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let installed = info["CFBundleShortVersionString"] as? String, !installed.isEmpty else { return false }
        // The same version as at the check can still be an older build of it.
        return installed != update.current && !Version.isNewer(update.latest, than: installed)
    }
}
