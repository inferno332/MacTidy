// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Folders and files the user never wants moved.
public struct ProtectedPaths: Sendable {
    private let store: JSONStore<[String]>
    public init() { store = .init(name: "protected.json") }
    init(store: JSONStore<[String]>) { self.store = store }

    public func load() -> [String] { store.load() ?? [] }
    public func save(_ paths: [String]) throws { try store.save(Array(Set(paths)).sorted()) }

    /// True when moving `path` would touch a protected item: the item itself,
    /// something inside it, or a folder that contains it.
    public static func blocks(_ path: String, _ protected: [String]) -> Bool {
        func key(_ text: String) -> String { text.precomposedStringWithCanonicalMapping.lowercased() }
        let path = key(path)
        return protected.map(key).contains { $0 == path || path.hasPrefix($0 + "/") || $0.hasPrefix(path + "/") }
    }
}
