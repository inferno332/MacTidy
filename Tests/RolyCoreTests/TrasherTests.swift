// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct TrasherTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    @Test func movesToTrashAndRestores() async throws {
        let file = try sandbox.file("Library/Caches/com.example/RolyTest-\(UUID().uuidString)")
        let trasher = Trasher(pathGuard: sandbox.pathGuard)
        let result = await trasher.move([.init(path: file.path, size: 10, purpose: .cache)])
        let item = try #require(result.moved.first)
        #expect(result.failures.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(FileManager.default.fileExists(atPath: item.trashed.path))

        let (restored, failures) = await trasher.restore([item])
        #expect(restored == [item])
        #expect(failures.isEmpty)
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test func protectedFileStaysAndOthersContinue() async throws {
        let key = try sandbox.file(".ssh/id")
        let cache = try sandbox.file("Library/Caches/a/RolyTest-\(UUID().uuidString)")
        let trasher = Trasher(pathGuard: sandbox.pathGuard)
        let result = await trasher.move([
            .init(path: key.path, size: 1, purpose: .cache), .init(path: cache.path, size: 1, purpose: .cache),
        ])
        #expect(result.failures.map(\.path) == [key.path])
        #expect(result.moved.count == 1)
        #expect(FileManager.default.fileExists(atPath: key.path))
        for item in result.moved { try? FileManager.default.removeItem(at: item.trashed) }
    }

    @Test func dataOfAToolStays() async throws {
        let model = try sandbox.file(".ollama/models/blob"), link = sandbox.home.appending(path: "work")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: model.deletingLastPathComponent())
        let paths = [model.path, link.path + "/blob"]
        let result = await Trasher(pathGuard: sandbox.pathGuard).move(paths.map { .init(path: $0, size: 1, purpose: .userFile) })
        #expect(result.moved.isEmpty)
        #expect(result.failures.map(\.reason) == paths.map { _ in PathRejection.ownedByTool("Ollama").localizedDescription })
        #expect(FileManager.default.fileExists(atPath: model.path))
    }

    /// Uninstalling Docker itself may take its data along.
    @Test func dataOfAnUninstalledToolMoves() async throws {
        let data = try sandbox.file("Library/Containers/com.docker.docker/RolyTest-\(UUID().uuidString)")
        let result = await Trasher(pathGuard: sandbox.pathGuard).move([.init(path: data.path, size: 1, purpose: .leftover)])
        #expect(result.moved.count == 1)
        for item in result.moved { try? FileManager.default.removeItem(at: item.trashed) }
    }

    @Test func restoreNeverOverwrites() async throws {
        let original = try sandbox.file("a/new", bytes: 3)
        let trashed = try sandbox.file("b/old", bytes: 9)
        let item = TrashedItem(original: original, trashed: trashed, size: 9)
        let (restored, failures) = await Trasher(pathGuard: sandbox.pathGuard).restore([item])
        #expect(restored.isEmpty)
        #expect(failures.count == 1)
        #expect(try Data(contentsOf: original).count == 3)
        #expect(FileManager.default.fileExists(atPath: trashed.path))
    }
}

struct RemovalJournalTests {
    let sandbox: Sandbox
    let journal: RemovalJournal
    init() throws {
        sandbox = try Sandbox()
        journal = RemovalJournal(folder: sandbox.root.appending(path: "support"))
    }

    private func item(_ name: String) throws -> TrashedItem {
        TrashedItem(original: URL(filePath: "/u/\(name)"), trashed: try sandbox.file("trash/\(name)"), size: 1)
    }

    @Test func bringsBackABatchThatWasCutOff() throws {
        let old = HistoryBatch(title: "Old", items: [try item("old")], date: .distantPast)
        let lost = HistoryBatch(title: "Lost", items: [])
        let first = try item("a"), second = try item("b")
        journal.append(first, to: lost)
        journal.append(second, to: lost)
        let found = journal.recover(into: [old])
        #expect(found.map(\.title) == ["Lost", "Old"])
        #expect(found[0].id == lost.id)
        #expect(found[0].items == [first, second])
        // Saved already: nothing is added twice.
        #expect(journal.recover(into: found) == found)
        journal.clear()
        #expect(journal.recover(into: [old]) == [old])
    }

    @Test func skipsRestoredFilesAndACutOffLine() throws {
        let batch = HistoryBatch(title: "Lost", items: [])
        let restored = TrashedItem(original: URL(filePath: "/u/x"), trashed: sandbox.home.appending(path: "gone"), size: 1)
        journal.append(restored, to: batch)
        let file = sandbox.root.appending(path: "support/moves.jsonl")
        try (Data(contentsOf: file) + Data(#"{"batch":"#.utf8)).write(to: file)
        let kept = try item("a")
        journal.append(kept, to: batch)
        #expect(journal.recover(into: []).flatMap(\.items) == [kept])
    }

    @Test func recordsEachFileBeforeTheNextMoves() async throws {
        let files = try (0..<2).map { try sandbox.file("Library/Caches/a/RolyTest-\($0)-\(UUID().uuidString)") }
        let batch = HistoryBatch(title: "Clean", items: []), journal = journal
        let result = await Trasher(pathGuard: sandbox.pathGuard).move(files.map { .init(path: $0.path, size: 1, purpose: .cache) }) { item in
            journal.append(item, to: batch)
            // The first file is on record while the second is still in place.
            if item.original.lastPathComponent == files[0].lastPathComponent {
                #expect(journal.recover(into: []).flatMap(\.items).count == 1)
                #expect(FileManager.default.fileExists(atPath: files[1].path))
            }
        }
        #expect(journal.recover(into: []).flatMap(\.items) == result.moved)
        #expect(result.moved.count == 2)
        for item in result.moved { try? FileManager.default.removeItem(at: item.trashed) }
    }

    @Test func historyKeepsOldBatchesThatCanBeRestored() throws {
        let gone = TrashedItem(original: URL(filePath: "/u/x"), trashed: sandbox.home.appending(path: "gone"), size: 1)
        let filler = (0..<100).map { HistoryBatch(title: "\($0)", items: [gone]) }
        let kept = HistoryBatch(title: "kept", items: [try item("a")])
        #expect(HistoryBatch.trimmed(filler + [.init(title: "empty", items: [gone]), kept]).suffix(2).map(\.title) == ["99", "kept"])
    }

    @Test func filesOnAnUnpluggedDriveStayInTheHistory() async throws {
        let disk = "/Volumes/RolyTest-\(UUID().uuidString)"
        let away = TrashedItem(original: URL(filePath: disk + "/a"), trashed: URL(filePath: disk + "/.Trashes/501/a"), size: 1)
        #expect(!away.isInTrash && away.isOnDisconnectedDisk && away.canComeBack)
        let filler = (0..<100).map { HistoryBatch(title: "\($0)", items: []) }, batch = HistoryBatch(title: "away", items: [away])
        #expect(HistoryBatch.trimmed(filler + [batch]).last?.title == "away")
        journal.append(away, to: batch)
        #expect(journal.recover(into: []).flatMap(\.items) == [away])
        let (restored, failures) = await Trasher(pathGuard: sandbox.pathGuard).restore([away])
        #expect(restored.isEmpty)
        #expect(failures.map(\.reason) == [RestoreError.diskNotConnected.localizedDescription])
        // Emptied from a disk that is there: gone for good.
        #expect(!TrashedItem(original: URL(filePath: "/u/x"), trashed: sandbox.home.appending(path: "gone"), size: 1).canComeBack)
    }

    @Test func aDamagedHistoryIsSetAside() throws {
        let folder = sandbox.root.appending(path: "store")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: folder.appending(path: "h.json"))
        #expect(JSONStore<[String]>(name: "h.json", folder: folder).loadOrSetAside() == nil)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.count == 1 && names[0].hasPrefix("h.json.damaged-"))
    }
}

struct LocalSnapshotsTests {
    @Test func countsOnlyTimeMachine() {
        let text = """
            Snapshots for disk /:
            com.apple.TimeMachine.2026-12-14-101010.local
            com.apple.os.update-MSUPrepareUpdate
            com.apple.TimeMachine.2026-12-14-111010.local
            """
        #expect(LocalSnapshots.parse(text) == 2)
        #expect(LocalSnapshots.parse("Snapshots for disk /:\n") == 0)
    }
}
