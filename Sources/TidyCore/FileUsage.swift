// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

/// When a file was last in use, and whether it has been left alone for a year.
public enum FileUsage {
    /// The latest of the times a file was opened, changed or put where it is.
    public static func lastUsed(opened: Date?, modified: Date?, added: Date?) -> Date? {
        [opened, modified, added].compactMap { $0 }.max()
    }

    public static func lastUsed(of url: URL) -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentAccessDateKey, .contentModificationDateKey, .addedToDirectoryDateKey])
        let spotlight = MDItemCreate(nil, url.path as CFString)
            .flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        return lastUsed(opened: spotlight ?? values?.contentAccessDate, modified: values?.contentModificationDate,
                        added: values?.addedToDirectoryDate)
    }

    public static func isUnused(lastUsed: Date?, now: Date = .now) -> Bool {
        guard let lastUsed, let limit = Calendar.current.date(byAdding: .year, value: -1, to: now) else { return false }
        return lastUsed < limit
    }
}
