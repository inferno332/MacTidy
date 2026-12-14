// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct SelectionTests {
    private func item(_ title: String, size: Int64, category: CleanCategory = .largeFile) -> CleanItem {
        CleanItem(category: category, title: title, location: "/Users/me/Movies/\(title)",
                  requests: [.init(path: "/Users/me/Movies/\(title)", size: size, purpose: .userFile)])
    }

    @Test func filterSearchesAndSorts() {
        let items = [item("b.mov", size: 1), item("a.mov", size: 2), item("c.zip", size: 3)]
        var filter = CleanFilter()
        #expect(filter.apply(to: items).map(\.title) == ["c.zip", "a.mov", "b.mov"])
        filter.order = .name
        filter.search = "MOV"
        // The folder name counts too, so "Movies" matches every item.
        #expect(filter.apply(to: items).map(\.title) == ["a.mov", "b.mov", "c.zip"])
        filter.search = ".zip"
        #expect(filter.apply(to: items).map(\.title) == ["c.zip"])
    }

    @Test func onlyPersonalFilesCanBePreviewed() {
        #expect(item("a.mov", size: 1).previewURL?.path == "/Users/me/Movies/a.mov")
        #expect(item("cache", size: 1, category: .appCache).previewURL == nil)
    }

    @Test func scanHistoryKeepsTheLatestFolders() throws {
        var history = ScanHistory()
        for index in 0..<ScanHistory.limit { history.record("/\(index)", sizes: ["a": 1]) }
        history.record("/0", sizes: ["a": 2])
        history.record("/new", sizes: [:])
        #expect(history["/0"] == ["a": 2])
        #expect(history["/1"] == nil)
        #expect(history["/2"] != nil)
        let copy = try JSONDecoder().decode(ScanHistory.self, from: JSONEncoder().encode(history))
        #expect(copy == history)
    }

    @Test func scanHistoryReadsTheOldFormat() throws {
        let old = try JSONEncoder().encode(["/Users/me": ["/Users/me/a": Int64(5)]])
        #expect(try JSONDecoder().decode(ScanHistory.self, from: old)["/Users/me"] == ["/Users/me/a": 5])
    }

    @Test func aRowKeepsOnlyTheFilesThatRemain() {
        let item = CleanItem(category: .appCache, title: "x", location: "/x", requests: [
            .init(path: "/x/1", size: 1, purpose: .cache), .init(path: "/x/2", size: 2, purpose: .cache)])
        #expect(item.keeping { $0.path == "/x/2" }?.size == 2)
        #expect(item.keeping { _ in false } == nil)
    }
}

@Suite struct UninstallPlanTests {
    private func app(_ name: String) -> InstalledApp {
        InstalledApp(url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: "test.\(name)", version: "1",
                     build: "1", feedURL: nil, isAppStore: false, lastUsed: nil)
    }

    private func entry(_ name: String, _ leftovers: [Leftover], isRunning: Bool = false) -> UninstallPlan.Entry {
        .init(app: app(name), size: 100, leftovers: leftovers, isRunning: isRunning)
    }

    private func data(_ path: String, isCertain: Bool = true) -> Leftover { .init(path: path, size: 10, isCertain: isCertain) }

    @Test func skipsRunningAppsAndTheirData() {
        let plan = UninstallPlan(entries: [entry("A", [data("/a")]), entry("B", [data("/b")], isRunning: true)], chosen: ["/a", "/b"])
        #expect(plan.removable.map(\.app.name) == ["A"])
        #expect(plan.skipped.map(\.app.name) == ["B"])
        #expect(plan.count == 2)
        #expect(plan.size == 110)
    }

    @Test func leavesOutUntickedAndUncertainData() {
        let plan = UninstallPlan(entries: [entry("A", [data("/a"), data("/off"), data("/guess", isCertain: false)])], chosen: ["/a", "/guess"])
        #expect(plan.data(afterMoving: [app("A").id]).flatMap(\.items).map(\.path) == ["/a"])
        #expect(plan.count == 2)
    }

    @Test func keepsDataOfAnAppThatDidNotMove() {
        let plan = UninstallPlan(entries: [entry("A", [data("/a")]), entry("B", [data("/b")])], chosen: ["/a", "/b"])
        let result = plan.data(afterMoving: [app("B").id])
        #expect(result.map(\.app.name) == ["B"])
        #expect(result.flatMap(\.items).map(\.path) == ["/b"])
        #expect(plan.data(afterMoving: []).isEmpty)
    }

    @Test func sharedDataMovesOnceAndOnlyWithBothApps() {
        let plan = UninstallPlan(entries: [entry("A", [data("/shared")]), entry("B", [data("/shared")])], chosen: ["/shared"])
        #expect(plan.count == 3)
        #expect(plan.size == 210)
        #expect(plan.data(afterMoving: [app("A").id]).isEmpty)
    }
}

@Suite struct KeptCopyTests {
    private func item(_ path: String) -> CleanItem {
        CleanItem(category: .project, title: path, location: path, requests: [.init(path: path, size: 1, purpose: .userFile)])
    }

    @Test func neverOffersAFolderThatHoldsTheLastCopy() {
        let items = ["/u/app/dist", "/u/app/dist2", "/u/app/dist/v/movie.mov", "/u/listed", "/u/skip/a"].map(item)
        let usable = items.usable(listed: ["/u/listed"], kept: ["/u/app/dist/v/movie.mov"], protected: ["/u/skip"])
        #expect(usable.map(\.location) == ["/u/app/dist2"])
    }
}

@Suite struct StartupMemoryTests {
    private func items(_ labels: String...) -> [StartupItem] {
        labels.map { .init(label: $0, file: URL(filePath: "/\($0).plist"), program: "/bin/ls", scope: .user, isEnabled: true, isProgramMissing: false) }
    }

    @Test func reportsOnlyItemsAddedAfterTheFirstRun() throws {
        let box = try Sandbox()
        let memory = StartupMemory(store: .init(name: "seen.json", folder: box.root))
        #expect(memory.newLabels(in: items("a", "b")).isEmpty)
        #expect(memory.newLabels(in: items("a", "b", "c")) == ["c"])
        // Looking at the overview alone does not mark it as seen.
        #expect(memory.newLabels(in: items("a", "c")) == ["c"])
        memory.markSeen(items("a", "c"))
        #expect(memory.newLabels(in: items("a", "b", "c")).isEmpty)
    }

    @Test func anEmptyFirstRunStillCounts() throws {
        let box = try Sandbox()
        let memory = StartupMemory(store: .init(name: "seen.json", folder: box.root))
        #expect(memory.newLabels(in: []).isEmpty)
        #expect(memory.newLabels(in: items("a")) == ["a"])
    }

    @Test func adviceNamesNewItems() {
        #expect(HealthAdvice.evaluate(disk: nil, details: nil, batteryCapacity: 70, brokenStartupItems: 0, newStartupItems: 2)
            == [.newStartupItems(count: 2), .wornBattery(capacity: 70)])
    }
}

@Suite struct NestedSelectionTests {
    private func item(_ location: String, _ paths: [String]) -> CleanItem {
        CleanItem(category: .other, title: location, location: location, requests: paths.map { .init(path: $0, size: 10, purpose: .userFile) })
    }

    @Test func movesOnlyTheOuterFolder() {
        let moving = [item("file", ["/u/dist/v/a.mov"]), item("folder", ["/u/dist"]), item("near", ["/u/dist2/b.mov"]),
                      item("part", ["/u/dist/x", "/u/y"]), item("again", ["/u/y"])].withoutNested
        #expect(moving.map(\.location) == ["folder", "near", "part"])
        #expect(moving.flatMap(\.requests).map(\.path) == ["/u/dist", "/u/dist2/b.mov", "/u/y"])
        #expect(moving.reduce(0) { $0 + $1.size } == 30)
    }
}

@Suite struct AppUsageTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func usage(daysAgo: Double?, isRunning: Bool = false) -> InstalledApp.Usage {
        InstalledApp(url: URL(filePath: "/Applications/A.app"), name: "A", bundleID: "x.a", version: "1", build: "1", feedURL: nil,
                     isAppStore: false, lastUsed: daysAgo.map { now.addingTimeInterval(-$0 * 86_400) }).usage(isRunning: isRunning, now: now)
    }

    @Test func unknownIsNeverCalledUnused() {
        #expect(usage(daysAgo: nil) == .unknown)
        #expect(usage(daysAgo: 200) == .unused)
        #expect(usage(daysAgo: 100) == .recent)
        #expect(usage(daysAgo: 200, isRunning: true) == .recent)
    }
}

@Suite struct ReleaseNotesTests {
    private func notes(_ fields: String) -> String? {
        Appcast.latest(in: Data("""
            <rss xmlns:sparkle="s"><channel><link>https://example.org/channel</link><item>\(fields)
            <enclosure url="https://example.org/a.zip" sparkle:version="2"/></item></channel></rss>
            """.utf8))?.notes?.absoluteString
    }

    @Test func takesOnlySecurePages() {
        #expect(notes("<link>https://example.org/l</link><sparkle:releaseNotesLink> https://example.org/n </sparkle:releaseNotesLink>") == "https://example.org/n")
        #expect(notes("<link>https://example.org/l</link><sparkle:releaseNotesLink>http://example.org/n</sparkle:releaseNotesLink>") == "https://example.org/l")
        #expect(notes("<link>https://example.org/a.dmg</link>") == nil)
        #expect(notes("<link>file:///etc/hosts</link>") == nil)
        #expect(notes("") == nil)
    }
}

@Suite struct DiskAlertTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let full = LiveMetrics.Usage(used: 95, total: 100), roomy = LiveMetrics.Usage(used: 50, total: 100)

    @Test func checksEveryHalfHour() {
        var alert = DiskAlert(lastNotified: nil)
        // The last step sets the clock back.
        let due = [0, 1_799, 1_800, 0].map { alert.isDue(now: start.addingTimeInterval($0)) }
        #expect(due == [true, false, true, true])
    }

    @Test func notifiesOnceADayAndOnlyWhenAlmostFull() {
        var alert = DiskAlert(lastNotified: nil)
        let told = [(roomy, 0.0), (full, 0), (full, 86_399)].map { alert.shouldNotify($0, now: start.addingTimeInterval($1)) }
        #expect(told == [false, true, false])
        // A restart keeps the date.
        var restarted = DiskAlert(lastNotified: alert.lastNotified)
        let later = [3_600.0, 86_400].map { restarted.shouldNotify(full, now: start.addingTimeInterval($0)) }
        #expect(later == [false, true])
    }
}
