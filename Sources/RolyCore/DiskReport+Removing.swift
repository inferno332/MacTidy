// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension DiskReport.Entry {
    init(name: String, path: String, size: Int64, isDir: Bool, scanStatus: ScanStatus?) {
        (self.name, self.path, self.size, self.isDir, self.scanStatus) = (name, path, size, isDir, scanStatus)
    }

    fileprivate func shrunk(by amount: Int64) -> DiskReport.Entry {
        .init(name: name, path: path, size: max(size - amount, 0), isDir: isDir, scanStatus: scanStatus)
    }
}

extension DiskReport {
    /// What this scan would show after the items moved to the Trash, without scanning again: they leave
    /// the lists, and the folders that held them get smaller. Nil when the scanned folder itself moved.
    /// `moved` holds the items the user picked, so none of them lies inside another.
    public func removing(_ moved: [(path: String, size: Int64)]) -> DiskReport? {
        if moved.contains(where: { Self.contains($0.path, path) }) { return nil }
        let inside = moved.filter { Self.contains(path, $0.path) && $0.path != path }
        func isGone(_ entry: Entry) -> Bool { inside.contains { Self.contains($0.path, entry.path) } }
        func shrink(_ entry: Entry) -> Entry {
            entry.shrunk(by: inside.filter { Self.contains(entry.path, $0.path) }.reduce(0) { $0 + $1.size })
        }
        return DiskReport(
            path: path, entries: entries?.filter { !isGone($0) }.map(shrink), largeFiles: largeFiles?.filter { !isGone($0) },
            totalSize: max(totalSize - inside.reduce(0) { $0 + $1.size }, 0), scanStatus: scanStatus)
    }

    /// True when `inner` is `outer` or lies under it.
    private static func contains(_ outer: String, _ inner: String) -> Bool {
        inner == outer || inner.hasPrefix(outer == "/" ? "/" : outer + "/")
    }
}
