// SPDX-License-Identifier: GPL-3.0-or-later

extension String {
    /// The path itself, then every folder around it, the closest first. The root is left out.
    /// Pages ask this for every listed file while they redraw, so it avoids the slower `NSString` calls.
    var pathAndFolders: [String] {
        var all = [self], folder = self[...]
        while let slash = folder.lastIndex(of: "/"), slash > folder.startIndex {
            folder = folder[..<slash]
            all.append(String(folder))
        }
        return all
    }
}
