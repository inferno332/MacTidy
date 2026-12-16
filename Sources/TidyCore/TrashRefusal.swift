// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Tells before the user confirms whether the Trash would refuse an item.
public enum TrashRefusal {
    public static func reason(
        for path: String, pathGuard: PathGuard = PathGuard(), protected: [String] = ProtectedPaths().load()
    ) -> PathRejection? {
        if let owner = ToolData.at(path) { return .ownedByTool(owner.tool) }
        do {
            let url = try pathGuard.validate(path, for: .userFile)
            let both = protected + protected.compactMap(PathGuard.canonical)
            return ProtectedPaths.blocks(url.path, both) || ProtectedPaths.blocks(path, both) ? .excluded : nil
        } catch {
            return error as? PathRejection
        }
    }
}
