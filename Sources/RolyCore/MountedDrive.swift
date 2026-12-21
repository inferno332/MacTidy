// SPDX-License-Identifier: GPL-3.0-or-later
import DiskArbitration
import Foundation
import IOKit

/// The volumes of one physical drive. They are ejected together, so they are shown together.
public struct MountedDrive: Identifiable, Equatable, Sendable {
    public let volumes: [MountedVolume]
    public var id: URL { volumes[0].id }
    public var name: String { volumes.map(\.name).formatted(.list(type: .and)) }

    /// Keeps the order of the first volume of each drive. A volume whose drive is unknown stays on its own.
    public static func group(_ volumes: [MountedVolume]) -> [MountedDrive] {
        var drives: [[MountedVolume]] = []
        for volume in volumes {
            if let id = volume.driveID, let index = drives.firstIndex(where: { $0[0].driveID == id }) {
                drives[index].append(volume)
            } else {
                drives.append([volume])
            }
        }
        return drives.map(MountedDrive.init)
    }

    /// The same number for every partition and APFS volume of one physical drive or disk image.
    /// Nil for network volumes.
    static func driveID(of volume: URL) -> UInt64? {
        guard let session = DASessionCreate(nil), let disk = DADiskCreateFromVolumePath(nil, session, volume as CFURL) else { return nil }
        var entry = DADiskCopyIOMedia(disk)
        defer { if entry != 0 { IOObjectRelease(entry) } }
        while entry != 0 {
            if IOObjectConformsTo(entry, "IOBlockStorageDevice") != 0 {
                var id: UInt64 = 0
                return IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS ? id : nil
            }
            var parent: io_registry_entry_t = 0
            IORegistryEntryGetParentEntry(entry, kIOServicePlane, &parent)
            IOObjectRelease(entry)
            entry = parent
        }
        return nil
    }
}
