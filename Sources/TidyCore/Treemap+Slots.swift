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
    public static func slots(for entries: [DiskReport.Entry], limit: Int = 60) -> [Slot] {
        let sized = entries.filter { $0.size > 0 }.sorted { $0.size > $1.size }
        guard sized.count > limit else { return sized.map(Slot.entry) }
        let rest = sized.dropFirst(limit - 1)
        let folded = Slot.smaller(count: rest.count, size: rest.reduce(0) { $0 + $1.size })
        return (sized.prefix(limit - 1).map(Slot.entry) + [folded]).sorted { $0.weight > $1.weight }
    }
}
