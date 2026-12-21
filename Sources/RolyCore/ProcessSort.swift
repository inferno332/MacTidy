// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The column and direction the process list is sorted by.
public struct ProcessSort: Equatable, Sendable {
    public enum Key: String, Sendable { case name, memory, cpu, power, pid }

    public private(set) var key: Key
    public private(set) var ascending: Bool

    public init(key: Key = .memory, ascending: Bool? = nil) {
        self.key = key
        self.ascending = ascending ?? Self.startsAscending(key)
    }

    /// Names start from A; sizes and counts start largest first.
    private static func startsAscending(_ key: Key) -> Bool { key == .name }

    /// A second click on the same column reverses it.
    public mutating func select(_ newKey: Key) {
        if newKey == key { ascending.toggle() } else { self = .init(key: newKey) }
    }

    public func areInOrder(_ first: ProcessGroup, _ second: ProcessGroup) -> Bool {
        let order: ComparisonResult = switch key {
        case .name: first.name.localizedStandardCompare(second.name)
        case .memory: Self.compare(first.memory, second.memory)
        case .cpu: Self.compare(first.cpu, second.cpu)
        // Unknown power sorts below an idle process.
        case .power: Self.compare(first.power ?? -1, second.power ?? -1)
        case .pid: Self.compare(first.main.pid, second.main.pid)
        }
        if order == .orderedSame { return first.id < second.id }
        return (order == .orderedAscending) == ascending
    }

    private static func compare<T: Comparable>(_ first: T, _ second: T) -> ComparisonResult {
        first < second ? .orderedAscending : first > second ? .orderedDescending : .orderedSame
    }
}
