// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension Treemap {
    /// One tile of the map: a real item, or the items too small to draw.
    public enum Slot: Identifiable, Equatable, Sendable {
        case entry(DiskReport.Entry)
        case smaller(count: Int, size: Int64)

        public var id: String {
            switch self {
            case .entry(let entry): entry.path
            case .smaller: "\u{0}smaller"
            }
        }

        public var weight: Double {
            switch self {
            case .entry(let entry): Double(entry.size)
            case .smaller(_, let size): Double(size)
            }
        }
    }

    /// The largest items and one tile that holds the size of all the others, so
    /// the tiles add up to what the folder holds. Largest first, as `layout` needs.
    /// Items below `smallestShare` of the total are folded too, however few there are.
    public static func slots(for entries: [DiskReport.Entry], limit: Int = 60, smallestShare: Double = 0) -> [Slot] {
        let sized = entries.filter { $0.size > 0 }.sorted { $0.size > $1.size }
        let smallest = Double(sized.reduce(0) { $0 + $1.size }) * smallestShare
        let large = sized.prefix { Double($0.size) >= smallest }.count
        let kept = min(large, sized.count > limit ? limit - 1 : limit)
        // A tile for one item is that item.
        guard sized.count - kept > 1 else { return sized.map(Slot.entry) }
        let rest = sized.dropFirst(kept)
        let folded = Slot.smaller(count: rest.count, size: rest.reduce(0) { $0 + $1.size })
        return (sized.prefix(kept).map(Slot.entry) + [folded]).sorted { $0.weight > $1.weight }
    }

    /// Weights to draw the slots with: none so small that it cannot be seen or clicked.
    public static func drawnWeights(_ slots: [Slot], smallestShare: Double) -> [Double] {
        let smallest = slots.reduce(0) { $0 + $1.weight } * smallestShare
        return slots.map { max($0.weight, smallest) }
    }
}
