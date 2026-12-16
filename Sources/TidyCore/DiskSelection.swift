// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Items the user picked on the Disk page, across folders. Nothing is picked
/// until the user does it.
public struct DiskSelection: Equatable, Sendable {
    public private(set) var picked: [String: DiskReport.Entry] = [:]

    public init() {}

    public var paths: Set<String> { Set(picked.keys) }
    public var isEmpty: Bool { picked.isEmpty }

    /// Replaces the picks among `visible` and keeps the ones in other folders.
    public mutating func replace(visible: [DiskReport.Entry], with paths: Set<String>) {
        for entry in visible { picked[entry.path] = paths.contains(entry.path) ? entry : nil }
    }

    public mutating func toggle(_ entry: DiskReport.Entry) {
        picked[entry.path] = picked[entry.path] == nil ? entry : nil
    }

    public mutating func remove(_ paths: some Sequence<String>) { paths.forEach { picked[$0] = nil } }

    /// Forgets items that moved, and anything picked inside them.
    public mutating func remove(under roots: [String]) {
        remove(paths.filter { path in roots.contains { path == $0 || path.hasPrefix($0 + "/") } })
    }

    /// Sizes may change after a scan.
    public mutating func refresh(with entries: [DiskReport.Entry]) {
        for entry in entries where picked[entry.path] != nil { picked[entry.path] = entry }
    }

    /// What would move. An item inside another picked folder moves with it, so
    /// it is left out here and its size is not counted twice.
    public var toMove: [DiskReport.Entry] {
        picked.values.filter { entry in
            var folder = (entry.path as NSString).deletingLastPathComponent
            while folder.count > 1 {
                if picked[folder] != nil { return false }
                folder = (folder as NSString).deletingLastPathComponent
            }
            return true
        }.sorted { $0.size > $1.size }
    }

    public var size: Int64 { toMove.reduce(0) { $0 + $1.size } }
}
