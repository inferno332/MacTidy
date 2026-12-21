// SPDX-License-Identifier: GPL-3.0-or-later

/// Remembers the startup items the user has had a chance to see.
public struct StartupMemory: Sendable {
    private let store: JSONStore<[String]>
    public init() { store = .init(name: "startup-seen.json") }
    init(store: JSONStore<[String]>) { self.store = store }

    /// Labels that were not there before. The first run has nothing to compare
    /// with, so it records everything and reports nothing.
    public func newLabels(in items: [StartupItem]) -> Set<String> {
        guard let seen = store.load() else {
            markSeen(items)
            return []
        }
        return Set(items.map(\.label)).subtracting(seen)
    }

    /// Adds to the list, so an item that goes away for a while is not new again.
    public func markSeen(_ items: [StartupItem]) {
        let seen = store.load()
        let all = Set(seen ?? []).union(items.map(\.label))
        guard seen == nil || all.count > Set(seen ?? []).count else { return }
        try? store.save(all.sorted())
    }
}
