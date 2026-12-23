// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The last folders scanned on the Disk page, newest first.
public struct RecentFolders: Equatable, Sendable {
    public static let limit = 5
    public private(set) var paths: [String]

    public init(_ paths: [String] = []) { self.paths = Array(paths.prefix(Self.limit)) }

    public mutating func record(_ path: String) {
        paths = Array(([path] + paths.filter { $0 != path }).prefix(Self.limit))
    }
}

public enum DiskShare {
    /// Share of `total` as a whole percent. Small shares show as "<1%" through `percentText`.
    public static func percentText(_ size: Int64, of total: Int64) -> String {
        guard total > 0, size > 0 else { return "0%" }
        let share = Double(size) / Double(total) * 100
        return share < 1 ? "<1%" : "\(Int(share.rounded()))%"
    }

    /// Space a volume reports as used that a whole-disk scan does not list: system areas, snapshots and the like.
    public static func unlisted(volumeUsed: Int64, scanned: Int64) -> Int64 { max(volumeUsed - scanned, 0) }
}

public struct MountedVolume: Identifiable, Equatable, Sendable {
    public let url: URL
    public let name: String
    public let free: Int64
    public let total: Int64
    public let isEjectable: Bool
    /// Can be unplugged or ejected, unlike a second built-in drive.
    public var isRemovable = false
    /// An installer image, for example. Nothing on it can be moved, so its free space means nothing.
    public var isReadOnly = false
    /// See `MountedDrive.driveID(of:)`.
    public var driveID: UInt64?
    public var id: URL { url }

    /// Mounted volumes other than the startup disk, which the whole-disk scan covers.
    public static func others() -> [MountedVolume] {
        let keys: Set<URLResourceKey> = [.volumeLocalizedNameKey, .volumeIsEjectableKey, .volumeIsInternalKey, .volumeIsReadOnlyKey,
                                         .volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: .skipHiddenVolumes) ?? []
        return urls.filter { $0.path != "/" }.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
            return MountedVolume(url: url, name: values.volumeLocalizedName ?? url.lastPathComponent,
                                 free: Int64(values.volumeAvailableCapacity ?? 0), total: Int64(values.volumeTotalCapacity ?? 0),
                                 isEjectable: values.volumeIsEjectable ?? false,
                                 isRemovable: values.volumeIsEjectable == true || values.volumeIsInternal == false,
                                 isReadOnly: values.volumeIsReadOnly ?? false,
                                 driveID: MountedDrive.driveID(of: url))
        }
    }
}
