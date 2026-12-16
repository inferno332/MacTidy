// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import TidyCore

struct ProcessSortTests {
    private let groups = ProcessGroup.build([
        .init(pid: 5, owner: 0, cpu: 1, memory: 30, path: "/x/beta"),
        .init(pid: 9, owner: 0, cpu: 9, memory: 10, path: "/x/alpha"),
        .init(pid: 2, owner: 0, cpu: 5, memory: 20, path: "/x/gamma"),
    ])

    private func names(_ sort: ProcessSort) -> [String] { groups.sorted(by: sort.areInOrder).map(\.name) }

    @Test func startsLargestFirstAndNamesFromA() {
        #expect(names(.init(key: .memory)) == ["beta", "gamma", "alpha"])
        #expect(names(.init(key: .name)) == ["alpha", "beta", "gamma"])
    }

    @Test func secondClickReverses() {
        var sort = ProcessSort(key: .memory)
        sort.select(.memory)
        #expect(names(sort) == ["alpha", "gamma", "beta"])
        sort.select(.pid)
        #expect(sort.ascending == false)
        #expect(names(sort) == ["alpha", "beta", "gamma"])
        sort.select(.name)
        #expect(sort.ascending)
    }
}
