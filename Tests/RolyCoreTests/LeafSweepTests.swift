// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct LeafSweepTests {
    @Test func scattersTheSameLeavesForTheSameSeed() {
        let first = LeafSweep(count: 50, width: 400, height: 200)
        #expect(first.leaves.count == 50)
        #expect(first.leaves == LeafSweep(count: 50, width: 400, height: 200).leaves)
        #expect(!first.isMoving)
    }

    @Test func keepsLeavesOffTheStones() {
        let stone = LeafSweep.Keepout(x: 200, y: 100, radius: 40)
        let field = LeafSweep(count: 120, width: 400, height: 200, keepouts: [stone])
        #expect(field.leaves.allSatisfy { hypot($0.x - 200, $0.y - 100) >= 40 })
    }

    @Test func pushesNearLeavesAwayAndLeavesFarOnesAlone() {
        var field = LeafSweep(count: 300, width: 400, height: 200)
        let before = field.leaves
        field.sweep(atX: 200, y: 100, dx: 0, dy: 0, radius: 40)
        field.settle()
        #expect(!field.isMoving)
        for (old, new) in zip(before, field.leaves) {
            let start = hypot(old.x - 200, old.y - 100)
            if start >= 40 {
                #expect(old.x == new.x && old.y == new.y)
            } else if start > 1, new.x > 0, new.x < 400, new.y > 0, new.y < 200 {
                #expect(hypot(new.x - 200, new.y - 100) > start)
            }
        }
    }

    @Test func carriesLeavesTheWayThePointerMoves() {
        var field = LeafSweep(count: 300, width: 400, height: 200)
        let before = field.leaves
        field.sweep(atX: 200, y: 100, dx: 20, dy: 0, radius: 40)
        field.settle()
        let moved = zip(before, field.leaves).filter { $0.0 != $0.1 }
        #expect(!moved.isEmpty)
        #expect(moved.map { $0.1.x - $0.0.x }.reduce(0, +) > 0)
    }

    @Test func leavesStayInsideTheGarden() {
        var field = LeafSweep(count: 300, width: 400, height: 200)
        for x in stride(from: 0.0, through: 400, by: 10) { field.sweep(atX: x, y: 5, dx: 10, dy: -8, radius: 60) }
        field.settle(limit: 1000)
        #expect(field.leaves.allSatisfy { (0...400).contains($0.x) && (0...200).contains($0.y) })
    }
}
