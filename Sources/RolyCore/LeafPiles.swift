// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// How much of a group of items is selected.
public enum GroupSelection: Equatable, Sendable {
    case none, some, all

    public init<ID: Hashable>(of ids: [ID], in selection: Set<ID>) {
        let chosen = ids.count(where: selection.contains)
        self = chosen == 0 ? .none : chosen == ids.count ? .all : .some
    }

    /// Selects the whole group, or clears it when all of it was selected already.
    /// Other items in the selection are kept.
    public static func toggling<ID: Hashable>(_ ids: [ID], in selection: Set<ID>) -> Set<ID> {
        GroupSelection(of: ids, in: selection) == .all ? selection.subtracting(ids) : selection.union(ids)
    }
}

/// Where the leaf piles of the Clean Up garden lie: one per group, larger for
/// more bytes, apart from each other, inside the field and clear of the parts
/// it keeps free (the card at the top left, the stones and basket on the right).
public enum LeafPiles {
    public struct Pile: Equatable, Sendable {
        public let x: Double, y: Double, radius: Double
    }

    /// Piles for `sizes`, in the same order, in points of a field of `width` by `height`.
    public static func layout(sizes: [Int64], width: Double, height: Double) -> [Pile] {
        guard let largest = sizes.max(), largest > 0, width > 0, height > 0 else {
            return sizes.map { _ in Pile(x: 0, y: 0, radius: 0) }
        }
        let smallest = height * 0.13, biggest = height * 0.27, gap = height * 0.04
        let spots = candidates(width: width, height: height)
        var placed: [Int: Pile] = [:]
        // The largest first, so it takes the spot nearest the middle.
        for index in sizes.indices.sorted(by: { (sizes[$0], $1) > (sizes[$1], $0) }) {
            let share = (Double(max(sizes[index], 0)) / Double(largest)).squareRoot()
            var radius = smallest + (biggest - smallest) * share
            var pile: Pile?
            while pile == nil, radius >= smallest * 0.5 {
                pile = spots.lazy.map { Pile(x: $0.x, y: $0.y, radius: radius) }.first { spot in
                    fits(spot, width: width, height: height) &&
                        placed.values.allSatisfy { hypot($0.x - spot.x, $0.y - spot.y) >= $0.radius + spot.radius + gap }
                }
                radius *= 0.85
            }
            placed[index] = pile ?? Pile(x: 0, y: 0, radius: 0)
        }
        return sizes.indices.map { placed[$0]! }
    }

    /// The free part of the field: right of the card, left of the stones.
    static func fits(_ pile: Pile, width: Double, height: Double) -> Bool {
        let insideField = pile.x - pile.radius >= 0 && pile.y - pile.radius * 0.6 >= 0 && pile.y + pile.radius * 0.6 <= height
        let clearOfCard = pile.x - pile.radius >= width * 0.36 || pile.y - pile.radius * 0.6 >= height * 0.58
        let clearOfStones = pile.x + pile.radius <= width * 0.84
        return insideField && clearOfCard && clearOfStones
    }

    /// Spots on a grid, nearest the middle of the free part first.
    static func candidates(width: Double, height: Double) -> [(x: Double, y: Double)] {
        let step = height * 0.05
        let middle = (x: width * 0.58, y: height * 0.52)
        var spots: [(x: Double, y: Double)] = []
        var y = step
        while y < height {
            var x = step
            while x < width {
                spots.append((x, y))
                x += step
            }
            y += step
        }
        // Piles are wider than tall, so distance across counts for less.
        return spots.sorted { hypot(($0.x - middle.x) / 2.2, $0.y - middle.y) < hypot(($1.x - middle.x) / 2.2, $1.y - middle.y) }
    }
}
