// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct GroupSelectionTests {
    @Test func readsHowMuchIsSelected() {
        #expect(GroupSelection(of: ["a", "b"], in: []) == .none)
        #expect(GroupSelection(of: ["a", "b"], in: ["a", "x"]) == .some)
        #expect(GroupSelection(of: ["a", "b"], in: ["a", "b", "x"]) == .all)
        #expect(GroupSelection(of: [String](), in: ["a"]) == .none)
    }

    @Test func selectsTheWholeGroupAndKeepsTheRest() {
        #expect(GroupSelection.toggling(["a", "b"], in: ["x"]) == ["a", "b", "x"])
        #expect(GroupSelection.toggling(["a", "b"], in: ["a", "x"]) == ["a", "b", "x"])
    }

    @Test func clearsOnlyTheGroupWhenAllOfItWasSelected() {
        #expect(GroupSelection.toggling(["a", "b"], in: ["a", "b", "x"]) == ["x"])
    }
}

struct LeafPilesTests {
    let width = 820.0, height = 250.0

    @Test(arguments: [1, 3, 6, 11])
    func pilesStayApartAndInTheFreePart(count: Int) {
        let sizes = (0..<count).map { Int64(1_000_000 * ($0 * 7 % 5 + 1)) }
        let piles = LeafPiles.layout(sizes: sizes, width: width, height: height)
        #expect(piles.count == count)
        for (index, pile) in piles.enumerated() {
            #expect(pile.radius > 0)
            #expect(LeafPiles.fits(pile, width: width, height: height))
            for other in piles[(index + 1)...] {
                #expect(hypot(pile.x - other.x, pile.y - other.y) >= pile.radius + other.radius)
            }
        }
    }

    @Test func moreBytesMakeALargerPile() {
        let piles = LeafPiles.layout(sizes: [10_000_000, 4_000_000_000, 300_000_000], width: width, height: height)
        #expect(piles[1].radius > piles[2].radius)
        #expect(piles[2].radius > piles[0].radius)
    }

    @Test func givesTheSameLayoutEveryTime() {
        let sizes: [Int64] = [5, 5, 9, 1]
        #expect(LeafPiles.layout(sizes: sizes, width: width, height: height) == LeafPiles.layout(sizes: sizes, width: width, height: height))
    }

    @Test func handlesNothingToShow() {
        #expect(LeafPiles.layout(sizes: [], width: width, height: height).isEmpty)
        #expect(LeafPiles.layout(sizes: [0], width: width, height: height) == [LeafPiles.Pile(x: 0, y: 0, radius: 0)])
    }
}
