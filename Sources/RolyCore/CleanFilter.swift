// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct CleanFilter: Equatable, Sendable {
    public enum Order: String, CaseIterable, Identifiable, Sendable {
        case size, name
        public var id: Self { self }
    }

    public var search = ""
    public var order = Order.size
    public var isSearching: Bool { !search.isEmpty }

    public init() {}

    /// Looks at the path as shown, so the name of the home folder does not match everything.
    public func matches(_ item: CleanItem) -> Bool {
        search.isEmpty || item.title.localizedStandardContains(search) || (item.location as NSString).abbreviatingWithTildeInPath.localizedStandardContains(search)
    }

    public func matches(_ item: ManagedItem) -> Bool {
        search.isEmpty || item.name.localizedStandardContains(search) || (item.path as NSString).abbreviatingWithTildeInPath.localizedStandardContains(search)
    }

    public func apply(to items: [CleanItem]) -> [CleanItem] {
        items.filter(matches).sorted {
            if order == .size, $0.size != $1.size { return $0.size > $1.size }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }
}
