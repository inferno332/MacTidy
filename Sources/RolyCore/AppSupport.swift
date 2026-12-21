// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Where Roly keeps its saved files in Application Support.
public enum AppSupport {
    public static let folderName = "Roly"
    public static let legacyFolderName = "MacTidy"

    public static var folder: URL {
        .applicationSupportDirectory.appending(path: folderName)
    }

    /// Moves saved data from the pre-rebrand `MacTidy` folder into `Roly` once,
    /// leaving newer `Roly` data untouched if it already exists.
    public static func migrateLegacyIfNeeded(in base: URL = .applicationSupportDirectory) {
        let fm = FileManager.default
        let destination = base.appending(path: folderName)
        let legacy = base.appending(path: legacyFolderName)
        guard !fm.fileExists(atPath: destination.path),
              fm.fileExists(atPath: legacy.path)
        else { return }
        try? fm.moveItem(at: legacy, to: destination)
    }
}
