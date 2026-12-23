// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Writes down each file the moment it reaches the Trash. The history is saved
/// when a batch ends, so after a crash this is what makes the files restorable.
public struct RemovalJournal: Sendable {
    private struct Entry: Codable { let batch: UUID, title: String, date: Date, item: TrashedItem }
    private struct Place: Hashable { let batch: UUID, trashed: URL }
    private let file: URL

    public init(folder: URL = AppSupport.folder) {
        file = folder.appending(path: "moves.jsonl")
    }

    public func append(_ item: TrashedItem, to batch: HistoryBatch) {
        guard let line = try? JSONEncoder().encode(Entry(batch: batch.id, title: batch.title, date: batch.date, item: item)) else { return }
        // The leading break keeps this entry whole if the last one was cut off.
        let data = Data("\n".utf8) + line + Data("\n".utf8)
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file)
        }
    }

    /// Adds the files that the saved history does not know about.
    public func recover(into saved: [HistoryBatch]) -> [HistoryBatch] {
        guard let data = try? Data(contentsOf: file), !data.isEmpty else { return saved }
        var batches = saved
        // Together with the move, because the Trash can give the same name to a later file.
        var known = Set(saved.flatMap { batch in batch.items.map { Place(batch: batch.id, trashed: $0.trashed) } })
        for line in data.split(separator: UInt8(ascii: "\n")) {
            // A file that was put back already is not in the Trash any more.
            guard let entry = try? JSONDecoder().decode(Entry.self, from: line), entry.item.canComeBack,
                  known.insert(Place(batch: entry.batch, trashed: entry.item.trashed)).inserted else { continue }
            if let index = batches.firstIndex(where: { $0.id == entry.batch }) {
                batches[index].items.append(entry.item)
            } else {
                batches.append(.init(title: entry.title, items: [entry.item], date: entry.date, id: entry.batch))
            }
        }
        return HistoryBatch.withoutReplaced(batches.sorted { $0.date > $1.date })
    }

    /// Call only once the history that holds every entry is saved.
    public func clear() {
        if FileManager.default.fileExists(atPath: file.path) { try? Data().write(to: file) }
    }
}
