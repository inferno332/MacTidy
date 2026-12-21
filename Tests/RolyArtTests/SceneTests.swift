// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import RolyArt

struct ReadingsTests {
    @Test func addsAndSubtractsByPosition() {
        let sum = Readings([1, 2]) + Readings([10, 20, 30])
        #expect(sum.values == [11, 22, 30])
        #expect((Readings([5, 5]) - Readings([2])).values == [3, 5])
    }

    @Test func scalesEveryValue() {
        var readings = Readings([2, 4])
        readings.scale(by: 0.5)
        #expect(readings.values == [1, 2])
        #expect(readings.magnitudeSquared == 5)
    }

    @Test func readsZeroPastTheEnd() {
        #expect(Readings([3])[4] == 0)
    }
}

struct SceneItemTests {
    private func item(_ id: String, _ weight: Double) -> SceneItem {
        SceneItem(id: id, title: id, detail: "", weight: weight)
    }

    @Test func clampsWeight() {
        #expect(item("a", 3).weight == 1)
        #expect(item("a", -1).weight == 0)
    }

    @Test func keepsAllWhenTheyFit() {
        let items = [item("a", 0.2), item("b", 1)]
        #expect(items.fitting(300, slot: 100).map(\.id) == ["a", "b"])
    }

    @Test func keepsTheLargestInTheirOrder() {
        let items = [item("a", 0.1), item("b", 1), item("c", 0.5), item("d", 0.3)]
        #expect(items.fitting(200, slot: 100).map(\.id) == ["b", "c"])
    }

    @Test func keepsOneWhenThereIsNoRoom() {
        let items = [item("a", 0.1), item("b", 1)]
        #expect(items.fitting(10, slot: 100).map(\.id) == ["b"])
    }
}
