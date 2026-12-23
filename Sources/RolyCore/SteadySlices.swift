// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The largest of many changing values, in an order that does not jump.
///
/// Readings arrive every few seconds. Sorted afresh each time, two apps of about the same
/// size would swap places again and again, under the pointer of someone about to click one.
public struct SteadySlices: Equatable, Sendable {
    public struct Slice: Equatable, Identifiable, Sendable {
        public let id: String
        public internal(set) var weight: Double
        /// Stays with the item for as long as it is shown. Always below `limit`.
        public let color: Int
    }

    /// Largest first, except for differences too small to move anything.
    public private(set) var slices: [Slice] = []
    private let limit: Int
    /// How much larger an item must be to pass the one before it, or to take its place.
    private static let lead = 1.15

    public init(limit: Int) { self.limit = limit }

    public mutating func update(_ values: [String: Double]) {
        let present = values.filter { $0.value > 0 }
        let shown = Set(slices.map(\.id))
        var rank: [String: Double] = [:]
        for (id, value) in present { rank[id] = shown.contains(id) ? value * Self.lead : value }
        let kept = Self.largestFirst(rank).prefix(limit)

        var next: [Slice] = []
        for var slice in slices where kept.contains(slice.id) {
            // Only the order is steady. The size is always the last reading.
            slice.weight = present[slice.id] ?? 0
            next.append(slice)
        }
        var unused = Set(0..<limit).subtracting(next.map(\.color)).sorted()
        for id in kept where !shown.contains(id) && !unused.isEmpty {
            next.append(Slice(id: id, weight: present[id] ?? 0, color: unused.removeFirst()))
        }
        for start in next.indices.dropFirst() {
            var index = start
            while index > 0, next[index].weight > next[index - 1].weight * Self.lead {
                next.swapAt(index, index - 1)
                index -= 1
            }
        }
        slices = next
    }

    /// Whether these values would look different: something new or gone, or a share that moved by at least `share`.
    public func differs(from values: [String: Double], by share: Double) -> Bool {
        let present = values.filter { $0.value > 0 }
        let current = slices.filter { $0.weight > 0 }
        guard Set(current.map(\.id)) == Set(present.keys) else { return true }
        let total = present.values.reduce(0, +)
        let before = current.reduce(0) { $0 + $1.weight }
        guard total > 0, before > 0 else { return total != before }
        return current.contains { slice in
            abs((present[slice.id] ?? 0) / total - slice.weight / before) >= share
        }
    }

    private static func largestFirst(_ values: [String: Double]) -> [String] {
        let sorted = values.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        return sorted.map(\.key)
    }
}
