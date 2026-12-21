// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Tells before the user confirms whether the Trash would refuse an item.
public enum TrashRefusal {
    public static func reason(
        for path: String, pathGuard: PathGuard = PathGuard(), protected: [String] = ProtectedPaths().load()
    ) -> PathRejection? {
        do {
            _ = try pathGuard.check(path, for: .userFile, protected: protected + protected.compactMap(PathGuard.canonical))
            return nil
        } catch {
            return error as? PathRejection
        }
    }
}
