// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct HistoryBatch: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let title: String
    public var items: [TrashedItem]
    public var size: Int64 { items.reduce(0) { $0 + $1.size } }

    public init(title: String, items: [TrashedItem], date: Date = .now, id: UUID = UUID()) {
        self.id = id
        self.date = date
        self.title = title
        self.items = items
    }

    /// The Trash gives a name out again only when the file that had it is gone. So a place in the Trash
    /// belongs to the newest move, and an older one must not put back the wrong file.
    public static func withoutReplaced(_ batches: [HistoryBatch]) -> [HistoryBatch] {
        var taken: Set<String> = [], left: [UUID: HistoryBatch] = [:]
        for var batch in batches.sorted(by: { $0.date > $1.date }) {
            let isFull = !batch.items.isEmpty
            batch.items.removeAll { !taken.insert($0.trashed.path).inserted }
            if !isFull || !batch.items.isEmpty { left[batch.id] = batch }
        }
        return batches.compactMap { left[$0.id] }
    }

    /// Keeps the newest 100, and older ones while their files can still be
    /// restored. The last limit only stops the file from growing forever.
    public static func trimmed(_ batches: [HistoryBatch]) -> [HistoryBatch] {
        batches.prefix(100) + batches.dropFirst(100).prefix(900).filter { $0.items.contains(where: \.canComeBack) }
    }
}

/// Small JSON files in Application Support.
public struct JSONStore<Value: Codable>: Sendable {
    private let file: URL

    public init(name: String, folder: URL = AppSupport.folder) {
        file = folder.appending(path: name)
    }

    public func load() -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    /// Keeps a file that cannot be read under another name, so the next save
    /// does not replace it.
    public func loadOrSetAside() -> Value? {
        if let value = load() { return value }
        try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("damaged-\(Int(Date.now.timeIntervalSince1970))"))
        return nil
    }

    public func save(_ value: Value) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: file, options: .atomic)
    }
}
