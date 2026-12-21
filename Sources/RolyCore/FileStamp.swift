// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What a path held when it was scanned. A file counts as changed when its
/// content or identity differs. A folder is only compared by identity, because
/// apps write into their cache folders all the time.
public struct FileStamp: Equatable, Sendable {
    private let device: dev_t
    private let inode: ino_t
    private let type: mode_t
    private let size: off_t
    private let seconds: Int
    private let nanoseconds: Int

    /// A path that cannot be read gets an empty stamp, which never matches.
    public init(path: String) {
        var info = stat()
        self.init(lstat(path, &info) == 0 ? info : stat())
    }

    init(_ info: stat) {
        let isFolder = info.st_mode & S_IFMT == S_IFDIR
        device = info.st_dev
        inode = info.st_ino
        type = info.st_mode & S_IFMT
        size = isFolder ? 0 : info.st_size
        seconds = isFolder ? 0 : info.st_mtimespec.tv_sec
        nanoseconds = isFolder ? 0 : info.st_mtimespec.tv_nsec
    }

    /// When a file was last changed. Not kept for folders.
    var modified: Date? { seconds == 0 ? nil : Date(timeIntervalSince1970: Double(seconds)) }
    public var exists: Bool { inode != 0 }
    public func matches(_ path: String) -> Bool { exists && self == FileStamp(path: path) }
}

/// The copy of a duplicate that stays. It must still be there, unchanged, when
/// another copy is moved.
public struct KeptCopy: Equatable, Sendable {
    let path: String
    let stamp: FileStamp
    var isUnchanged: Bool { stamp.matches(path) }
}
