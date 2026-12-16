// SPDX-License-Identifier: GPL-3.0-or-later

/// How much MacTidy has moved to the Trash in all. Kept as its own number,
/// because old history entries are dropped. What is restored is taken off again.
public struct MovedTotal: Codable, Equatable, Sendable {
    public private(set) var bytes: Int64

    /// Starts from what the history still knows.
    public init(_ batches: [HistoryBatch] = []) { bytes = batches.reduce(0) { $0 + $1.size } }

    public mutating func add(_ items: [TrashedItem]) { bytes += Self.size(items) }
    public mutating func takeBack(_ items: [TrashedItem]) { bytes = max(bytes - Self.size(items), 0) }

    private static func size(_ items: [TrashedItem]) -> Int64 { items.reduce(0) { $0 + $1.size } }
}
