// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum CleanCategory: String, CaseIterable, Identifiable, Sendable {
    case appCache, browser, developer, project, installer, duplicate, largeFile, orphan, aiSession, system, other
    public var id: Self { self }
    /// Apps and tools rebuild these on their own.
    public var isRebuildable: Bool { self == .appCache || self == .browser || self == .developer }
}

/// One row to review. It may cover several files in the same place.
public struct CleanItem: Identifiable, Equatable, Sendable {
    public let category: CleanCategory
    public let title: String
    public let location: String
    public internal(set) var requests: [RequestInfo]
    /// An installer whose app is already on this Mac.
    public internal(set) var isInstalled = false
    /// In iCloud: moving it here also removes it from the user's other devices.
    public internal(set) var isSynced = false
    public var id: String { "\(category.rawValue):\(location)" }
    public var size: Int64 { requests.reduce(0) { $0 + $1.size } }
    /// A file of the user's own, worth a look before it is selected.
    public var previewURL: URL? {
        [.duplicate, .largeFile, .installer].contains(category) ? requests.first.map { URL(filePath: $0.path) } : nil
    }

    /// When the first and the last of these chats ended.
    public var sessionDates: ClosedRange<Date>? {
        let dates = category == .aiSession ? requests.compactMap(\.stamp.modified) : []
        guard let first = dates.min(), let last = dates.max() else { return nil }
        return first...last
    }

    public struct RequestInfo: Equatable, Sendable {
        public let path: String
        public let size: Int64
        public let purpose: PathGuard.Purpose
        /// What was found at the path. The move is refused when it differs later.
        let stamp: FileStamp
        /// For a duplicate: the copy that stays.
        let kept: KeptCopy?
        public var removal: RemovalRequest { .init(path: path, size: size, purpose: purpose, stamp: stamp, kept: kept) }

        init(path: String, size: Int64, purpose: PathGuard.Purpose, stamp: FileStamp? = nil, kept: KeptCopy? = nil) {
            self.path = path
            self.size = size
            self.purpose = purpose
            self.stamp = stamp ?? FileStamp(path: path)
            self.kept = kept
        }
    }

    /// The same row with fewer files, or nil when none is left.
    public func keeping(_ isKept: (RequestInfo) -> Bool) -> CleanItem? {
        with(requests.filter(isKept))
    }

    /// Measures caches again after the app that writes them has quit. A chat
    /// that was used in the meantime is no longer old, so it is left out.
    public func remeasured() async -> CleanItem? {
        if category == .aiSession { return keeping { $0.stamp.matches($0.path) } }
        return with(requests.filter { FileStamp(path: $0.path).exists }.map {
            .init(path: $0.path, size: FileSize.allocated(at: URL(filePath: $0.path)), purpose: $0.purpose)
        })
    }

    private func with(_ requests: [RequestInfo]) -> CleanItem? {
        guard !requests.isEmpty else { return nil }
        var copy = self
        copy.requests = requests
        return copy
    }

    /// What "Always Skip" saves. The folder of a row with several files, so new
    /// files in it are skipped too, unless that folder is shared with others.
    public func skipPaths(home: String = URL.homeDirectory.path) -> [String] {
        let paths = requests.map(\.path)
        guard paths.count > 1, location.hasPrefix(home + "/"), paths.allSatisfy({ $0.hasPrefix(location + "/") }) else { return paths }
        let parts = location.dropFirst(home.count + 1).split(separator: "/")
        // `~/.npm` or `~/Library/Caches` hold far more than this row showed.
        return parts.count >= (parts[0].lowercased() == "library" ? 3 : 2) ? [location] : paths
    }
}

extension [CleanItem] {
    public var totalSize: Int64 { reduce(0) { $0 + $1.size } }
    /// Only what apps and tools make again. The rest needs a look first.
    public var rebuildableSize: Int64 { filter(\.category.isRebuildable).totalSize }

    /// Splits what apps and tools make again into what can move now and what an open app still uses.
    public func rebuildable(whileOpen apps: OpenApps) -> (ready: Int64, inUse: Int64) {
        let safe = filter(\.category.isRebuildable)
        // As the selection counts it, so the number on the page is the number in the bar below.
        let ready = safe.filter { apps.owner(of: $0) == nil }.withoutNested.totalSize
        return (ready, Swift.max(safe.withoutNested.totalSize - ready, 0))
    }

    /// Leaves out files that move anyway, because a folder around them is in the
    /// list too. Each path stays once.
    public var withoutNested: [CleanItem] {
        let paths = Set(flatMap(\.requests).map(\.path))
        var seen = Set<String>()
        return compactMap { item in
            item.keeping { request in
                guard !request.path.pathAndFolders.dropFirst().contains(where: paths.contains) else { return false }
                return seen.insert(request.path).inserted
            }
        }
    }

    /// What is left once the files at `moved` are in the Trash. An app may have made a new, small folder
    /// in the same place already, so a path that moved goes whether or not something is there now.
    public func afterMoving(_ moved: Set<String>) -> [CleanItem] {
        compactMap { item in
            item.keeping { request in
                !request.path.pathAndFolders.contains(where: moved.contains) && FileStamp(path: request.path).exists
            }
        }
    }

    /// Marks files that iCloud syncs, and leaves out synced build folders.
    public func checkingSync(isSynced: @Sendable (String) -> Bool = Self.isInCloud) async -> [CleanItem] {
        compactMap { item in
            guard item.category == .project || item.previewURL != nil, isSynced(item.location) else { return item }
            var copy = item
            copy.isSynced = true
            return item.category == .project ? nil : copy
        }
    }

    public static func isInCloud(_ path: String) -> Bool {
        (try? URL(filePath: path).resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem == true
    }

    /// Drops rows already listed under another heading or inside a listed folder, rows on the Always Skip
    /// list, and rows that hold the last copy of a duplicate, also when that
    /// copy sits deep inside a folder.
    public func usable(listed: Set<String>, kept: Set<String>, protected: [String]) -> [CleanItem] {
        let holdsKept = Set(kept.flatMap(\.pathAndFolders))
        return filter { item in
            !item.requests.contains { request in
                holdsKept.contains(request.path) || ProtectedPaths.blocks(request.path, protected)
                    || request.path.pathAndFolders.contains(where: listed.contains)
            }
        }
    }
}
