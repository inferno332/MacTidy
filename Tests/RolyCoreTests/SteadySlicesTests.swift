// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import RolyCore

struct SteadySlicesTests {
    @Test func startsWithTheLargestFirst() {
        var slices = SteadySlices(limit: 2)
        slices.update(["a": 1, "b": 5, "c": 3, "idle": 0])
        #expect(slices.slices.map(\.id) == ["b", "c"])
        #expect(slices.slices.map(\.weight) == [5, 3])
    }

    @Test func aSmallLeadMovesNothing() {
        var slices = SteadySlices(limit: 2)
        slices.update(["a": 100, "b": 98])
        slices.update(["a": 100, "b": 105, "c": 104])
        #expect(slices.slices.map(\.id) == ["a", "b"])
        #expect(slices.slices.map(\.weight) == [100, 105])
    }

    @Test func aClearLeadDoes() {
        var slices = SteadySlices(limit: 2)
        slices.update(["a": 100, "b": 98])
        slices.update(["a": 100, "b": 300])
        #expect(slices.slices.map(\.id) == ["b", "a"])
    }

    @Test func coloursStayAndAreReused() throws {
        var slices = SteadySlices(limit: 2)
        slices.update(["a": 3, "b": 2])
        let b = try #require(slices.slices.last)
        slices.update(["b": 2, "c": 9])
        #expect(slices.slices.first { $0.id == "b" }?.color == b.color)
        #expect(Set(slices.slices.map(\.color)) == [0, 1])
    }

    @Test("Only a change the eye could see counts as different")
    func differs() {
        var slices = SteadySlices(limit: 3)
        slices.update(["a": 500, "b": 500])
        #expect(!slices.differs(from: ["a": 504, "b": 500], by: 0.01))
        #expect(slices.differs(from: ["a": 600, "b": 500], by: 0.01))
        #expect(slices.differs(from: ["a": 500, "b": 500, "c": 1], by: 0.01))
        #expect(slices.differs(from: ["a": 500], by: 0.01))
    }
}
