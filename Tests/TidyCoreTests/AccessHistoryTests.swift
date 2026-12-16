// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct AccessHistoryTests {
    private func temporaryFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "probe")
        try Data("x".utf8).write(to: file)
        return file
    }

    @Test func readableFileIsGranted() throws {
        #expect(FullDiskAccess(probes: [try temporaryFile()]).status() == .granted)
    }

    @Test func unreadableFileIsDenied() throws {
        let file = try temporaryFile()
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: file.path)
        #expect(FullDiskAccess(probes: [file]).status() == .denied)
    }

    @Test func missingFileIsUnknown() {
        #expect(FullDiskAccess(probes: [URL(filePath: "/nonexistent/\(UUID().uuidString)")]).status() == .unknown)
    }

    private func item(_ path: String) -> TrashedItem {
        TrashedItem(original: URL(filePath: path), trashed: URL(filePath: "/trash" + path), size: 10)
    }

    @Test func searchMatchesPathsAndTitle() {
        let batch = HistoryBatch(title: "Caches", items: [item("/Users/a/Library/Caches/Foo")])
        #expect(batch.matches(""))
        #expect(batch.matches("foo"))
        #expect(batch.matches("caches"))
        #expect(!batch.matches("bar"))
    }

    @Test func daysAreNewestFirst() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let early = HistoryBatch(title: "a", items: [], date: day)
        let late = HistoryBatch(title: "b", items: [], date: day.addingTimeInterval(60))
        let older = HistoryBatch(title: "c", items: [], date: day.addingTimeInterval(-3 * 86400))
        let days = HistoryBatch.days(of: [older, early, late], calendar: calendar)
        #expect(days.count == 2)
        #expect(days[0].batches.map(\.title) == ["b", "a"])
        #expect(days[1].batches.map(\.title) == ["c"])
    }
}
