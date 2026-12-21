// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

@Suite struct DiskGrowthTests {
    private let day: TimeInterval = 86_400
    private let start = Date(timeIntervalSince1970: 1_000_000)

    @Test func keepsTheLatestFolders() throws {
        var history = ScanHistory()
        for index in 0..<ScanHistory.limit { history.record("/\(index)", total: 1, sizes: ["a": 1], now: start) }
        history.record("/new", total: 0, sizes: [:], now: start)
        #expect(history["/0"] == nil)
        #expect(history["/1"] != nil)
        let copy = try JSONDecoder().decode(ScanHistory.self, from: JSONEncoder().encode(history))
        #expect(copy == history)
    }

    @Test func aRescanWithinADayKeepsTheBaseline() {
        var history = ScanHistory()
        history.record("/f", total: 10, sizes: ["/f/a": 10], now: start)
        history.record("/f", total: 99, sizes: ["/f/a": 99], now: start.addingTimeInterval(day - 1))
        #expect(history["/f"]?.sizes == ["/f/a": 10])
        #expect(history["/f"]?.date == start)
        history.record("/f", total: 99, sizes: ["/f/a": 99], now: start.addingTimeInterval(day))
        #expect(history["/f"]?.sizes == ["/f/a": 99])
    }

    @Test func growthIsMeasuredFromTheBaseline() {
        var history = ScanHistory()
        history.record("/f", total: 100, sizes: ["/f/a": 60, "/f/b": 40, "/f/gone": 1], now: start)
        let growth = history["/f"]?.growth(total: 130, sizes: ["/f/a": 90, "/f/b": 40, "/f/new": 5])
        #expect(growth?.since == start)
        #expect(growth?.totalChange == 30)
        #expect(growth?.changes == ["/f/a": 30])
    }

    @Test func namesTheGrowersOnlyAfterAGigabyte() {
        let changes: [String: Int64] = ["/f/a": 5, "/f/b": 20, "/f/c": -9, "/f/d": 1, "/f/e": 7]
        let small = ScanGrowth(since: nil, totalChange: ScanGrowth.notable - 1, changes: changes)
        let large = ScanGrowth(since: nil, totalChange: ScanGrowth.notable, changes: changes)
        #expect(small.largestGrowers().isEmpty)
        #expect(large.largestGrowers().map(\.path) == ["/f/b", "/f/e", "/f/a"])
    }

    @Test func readsTheFormatWithScanOrderAndNoDates() throws {
        let old = Data(#"{"sizes":{"/a":{"/a/x":5},"/b":{}},"order":["/b","/a","/stale"]}"#.utf8)
        let history = try JSONDecoder().decode(ScanHistory.self, from: old)
        #expect(history["/a"] == .init(date: nil, total: nil, sizes: ["/a/x": 5]))
        #expect(history["/stale"] == nil)
        #expect(history["/a"]?.growth(total: 9, sizes: ["/a/x": 8]) == ScanGrowth(since: nil, totalChange: nil, changes: ["/a/x": 3]))
    }

    @Test func readsTheOldestFormat() throws {
        let old = try JSONEncoder().encode(["/Users/me": ["/Users/me/a": Int64(5)]])
        #expect(try JSONDecoder().decode(ScanHistory.self, from: old)["/Users/me"]?.sizes == ["/Users/me/a": 5])
    }

    @Test func aBaselineWithoutADateIsReplacedByTheNextScan() throws {
        var history = try JSONDecoder().decode(ScanHistory.self, from: Data(#"{"/f":{"/f/a":1}}"#.utf8))
        history.record("/f", total: 2, sizes: ["/f/a": 2], now: start)
        #expect(history["/f"]?.date == start)
    }

    @Test func aFileThatCannotBeReadIsSetAsideAndTheNextSaveWorks() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "scans-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "scans.json"))
        let store = JSONStore<ScanHistory>(name: "scans.json", folder: folder)
        #expect(store.loadOrSetAside() == nil)
        var fresh = ScanHistory()
        fresh.record("/f", total: 1, sizes: [:], now: start)
        try store.save(fresh)
        #expect(store.load() == fresh)
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.contains("damaged") }
        #expect(kept.count == 1)
    }

    // MARK: After a move

    private func entry(_ path: String, _ size: Int64, dir: Bool = true) -> DiskReport.Entry {
        .init(name: (path as NSString).lastPathComponent, path: path, size: size, isDir: dir, scanStatus: .complete)
    }

    private var report: DiskReport {
        DiskReport(path: "/r", entries: [entry("/r/a", 70), entry("/r/b", 20), entry("/r/c.bin", 10, dir: false)],
                   largeFiles: [entry("/r/a/big.mov", 50, dir: false), entry("/r/b/x.zip", 15, dir: false)], totalSize: 100, scanStatus: .complete)
    }

    @Test func removingAFolderDropsItAndItsLargeFiles() throws {
        let result = try #require(report.removing([("/r/a", 70)]))
        #expect(result.entries?.map(\.path) == ["/r/b", "/r/c.bin"])
        #expect(result.largeFiles?.map(\.path) == ["/r/b/x.zip"])
        #expect(result.totalSize == 30)
    }

    @Test func removingAFileInsideShrinksItsFolders() throws {
        let result = try #require(report.removing([("/r/a/big.mov", 50)]))
        #expect(result.entries?.map(\.size) == [20, 20, 10])
        #expect(result.largeFiles?.map(\.path) == ["/r/b/x.zip"])
        #expect(result.totalSize == 50)
    }

    @Test func ignoresItemsElsewhereAndGivesNothingWhenTheFolderMoved() throws {
        #expect(try #require(report.removing([("/other/a", 5), ("/rx", 5)])).totalSize == 100)
        #expect(report.removing([("/r", 100)]) == nil)
        #expect(report.removing([("/", 100)]) == nil)
    }

    @Test func aLongPathKeepsTheStartAndTheEnd() {
        #expect(FolderTrail.levels(count: 5).hidden.isEmpty)
        let levels = FolderTrail.levels(count: 8)
        #expect(levels.before == 0..<1 && levels.hidden == 1..<6 && levels.after == 6..<8)
    }
}
