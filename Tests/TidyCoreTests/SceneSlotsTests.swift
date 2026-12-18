// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import TidyCore

struct SceneSlotsTests {
    @Test(arguments: [1, 4, 12, 40])
    func slotsStayApartInOrderAndInside(count: Int) {
        let weights = (0..<count).map { Double($0 * 7 % 5 + 1) }
        let slots = SceneSlots.row(weights: weights, width: 800, height: 170, margin: 20, smallest: 14, largest: 50)
        #expect(slots.count == count)
        for (left, right) in zip(slots, slots.dropFirst()) {
            #expect(right.x - left.x >= left.radius + right.radius - 0.001)
        }
        for slot in slots {
            #expect(slot.x - slot.radius >= 20 - 0.001 && slot.x + slot.radius <= 780 + 0.001)
            #expect(slot.y >= 0 && slot.y <= 170)
        }
    }

    @Test func heavierThingsAreLarger() {
        let slots = SceneSlots.row(weights: [1, 100, 10], width: 800, height: 170, smallest: 10, largest: 50)
        #expect(slots[1].radius == 50)
        #expect(slots[2].radius > slots[0].radius)
    }

    @Test func handlesNothingAndZeroWeights() {
        #expect(SceneSlots.row(weights: [], width: 800, height: 170, smallest: 10, largest: 50).isEmpty)
        #expect(SceneSlots.row(weights: [0, 0], width: 800, height: 170, smallest: 10, largest: 50).allSatisfy { $0.radius == 10 })
        #expect(SceneSlots.row(weights: [1], width: 10, height: 170, margin: 20, smallest: 10, largest: 50).isEmpty)
    }
}
