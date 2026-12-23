// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A file that maintenance found and the user may move to the Trash.
public struct MaintenanceFind: Identifiable, Equatable, Sendable {
    public let path: String
    public let size: Int64
    /// When it was last written.
    public let modified: Date
    /// What was there when it was found.
    let stamp: FileStamp
    public var id: String { path }
    public var name: String { URL(filePath: path).lastPathComponent }

    /// Uses the leftover rules, the only ones that allow `~/Library/Saved Application State`
    /// and `~/Library/Preferences`. The stamp makes the move fail if the item changed after the scan.
    public var request: RemovalRequest {
        // The stamp of a folder does not show new files inside it. An empty one never matches.
        let isInUseAgain = MaintenanceFinds.newestWrite(in: URL(filePath: path)).map { $0 > modified } ?? false
        return RemovalRequest(path: path, size: size, purpose: .leftover, stamp: isInUseAgain ? FileStamp(stat()) : stamp)
    }
}

public enum MaintenanceFinds {
    public static let savedStateAge: TimeInterval = 30 * 86_400

    /// Saved window states that nothing has written to for 30 days.
    public static func staleSavedStates(
        library: URL = URL.homeDirectory.appending(path: "Library"), now: Date = .now
    ) -> [MaintenanceFind] {
        let folder = library.appending(path: "Saved Application State")
        let states = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return states.filter { $0.pathExtension == "savedState" }.compactMap { url in
            let stamp = FileStamp(path: url.path)
            guard let modified = newestWrite(in: url), now.timeIntervalSince(modified) > savedStateAge else { return nil }
            return MaintenanceFind(path: url.path, size: FileSize.allocated(at: url), modified: modified, stamp: stamp)
        }.sorted { $0.modified < $1.modified }
    }

    /// Preference files that cannot be read as a property list. Apple's own are left alone.
    public static func brokenPreferences(library: URL = URL.homeDirectory.appending(path: "Library")) -> [MaintenanceFind] {
        let folder = library.appending(path: "Preferences")
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        return files.filter { $0.pathExtension == "plist" && !$0.lastPathComponent.hasPrefix("com.apple.") }.compactMap { url in
            // Before the file is read, so a later change shows.
            let stamp = FileStamp(path: url.path)
            guard let data = try? Data(contentsOf: url),
                  (try? PropertyListSerialization.propertyList(from: data, format: nil)) == nil
            else { return nil }
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            return MaintenanceFind(path: url.path, size: Int64(data.count), modified: modified, stamp: stamp)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// A saved state is rewritten inside its folder, so the folder's own date is not enough.
    fileprivate static func newestWrite(in folder: URL) -> Date? {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey]
        let inside = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
        let dates = ([folder] + inside).compactMap { try? $0.resourceValues(forKeys: keys).contentModificationDate }
        return dates.max()
    }
}
