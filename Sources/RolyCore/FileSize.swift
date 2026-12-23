// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

public enum FileSize {
    /// Space used on disk, without following links or entering other volumes.
    /// `fts` reads a large folder in about two thirds of the time `FileManager` takes.
    public static func allocated(at url: URL) -> Int64 {
        url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return 0 }
            var roots = [UnsafeMutablePointer(mutating: path), nil]
            // Without FTS_NOCHDIR the walk would change the working directory.
            guard let tree = fts_open(&roots, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return 0 }
            defer { fts_close(tree) }
            var total: Int64 = 0
            while !Task.isCancelled, let entry = fts_read(tree) {
                switch Int32(entry.pointee.fts_info) {
                case FTS_F, FTS_SL, FTS_DEFAULT: total += Int64(entry.pointee.fts_statp.pointee.st_blocks) * 512
                default: break
                }
            }
            return total
        }
    }

    /// Measures several at once and reports each size as soon as it is known.
    /// A cancelled search reports nothing more, so no size is counted halfway.
    public static func measure(
        _ urls: [URL], isolation: isolated (any Actor)? = #isolation, report: (URL, Int64) -> Void
    ) async {
        // More than four wait for the same disk. Half the cores stay free for other work.
        let limit = max(1, min(4, ProcessInfo.processInfo.activeProcessorCount / 2))
        var waiting = urls[...]
        await withTaskGroup(of: (URL, Int64).self) { group in
            // The closure stays on the caller's actor only when it uses `isolation`. Without this,
            // `report` changed the caller's state from another thread and Roly crashed.
            _ = isolation
            for url in waiting.prefix(limit) { group.addTask { (url, allocated(at: url)) } }
            waiting = waiting.dropFirst(limit)
            while let (url, size) = await group.next(), !Task.isCancelled {
                report(url, size)
                if let next = waiting.popFirst() { group.addTask { (next, allocated(at: next)) } }
            }
        }
    }
}
