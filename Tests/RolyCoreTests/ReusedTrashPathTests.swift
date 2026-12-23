// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

/// The Trash was emptied, and a later file got the name of an earlier one.
struct ReusedTrashPathTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "ReusedTrash-\(UUID().uuidString)")

    private func item(_ original: String, trashed: String) -> TrashedItem {
        .init(original: URL(filePath: original), trashed: folder.appending(path: trashed), size: 1)
    }

    @Test func onlyTheNewestMoveKeepsAPlaceInTheTrash() {
        let old = HistoryBatch(title: "Old", items: [item("/a/node_modules", trashed: "node_modules"), item("/a/x", trashed: "x")],
                               date: Date(timeIntervalSince1970: 100))
        let new = HistoryBatch(title: "New", items: [item("/b/node_modules", trashed: "node_modules")], date: Date(timeIntervalSince1970: 200))

        for order in [[new, old], [old, new]] {
            let left = HistoryBatch.withoutReplaced(order)
            #expect(left.map(\.id) == order.map(\.id))
            #expect(left.first { $0.id == new.id } == new)
            #expect(left.first { $0.id == old.id }?.items.map(\.original.path) == ["/a/x"])
        }
    }

    @Test func aMoveWithNothingLeftGoes() {
        let old = HistoryBatch(title: "Old", items: [item("/a/f", trashed: "f")], date: Date(timeIntervalSince1970: 100))
        let new = HistoryBatch(title: "New", items: [item("/b/f", trashed: "f")], date: Date(timeIntervalSince1970: 200))
        #expect(HistoryBatch.withoutReplaced([new, old]) == [new])
    }

    @Test func differentPlacesStay() {
        let batches = [HistoryBatch(title: "A", items: [item("/a/f", trashed: "f")]), HistoryBatch(title: "B", items: [item("/a/f", trashed: "f 2")])]
        #expect(HistoryBatch.withoutReplaced(batches) == batches)
    }

    @Test func aCrashDoesNotHideALaterFileWithAnOldName() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let later = item("/b/f", trashed: "f")
        try Data("later".utf8).write(to: later.trashed)
        let saved = HistoryBatch(title: "Old", items: [item("/a/f", trashed: "f")], date: Date(timeIntervalSince1970: 100))
        let journal = RemovalJournal(folder: folder)
        let lost = HistoryBatch(title: "New", items: [])
        journal.append(later, to: lost)

        let found = journal.recover(into: [saved])
        #expect(found.map(\.id) == [lost.id])
        #expect(found.flatMap(\.items) == [later])
    }
}
