// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

private func entry(_ path: String, _ size: Int64, isDir: Bool = false) -> DiskReport.Entry {
    let json = #"{"name":"\#((path as NSString).lastPathComponent)","path":"\#(path)","size":\#(size),"is_dir":\#(isDir)}"#
    return try! MoleJSON.decode(DiskReport.Entry.self, from: Data(json.utf8))
}

private func app(_ name: String, id: String = "org.example.app", used: Date? = nil, activity: Date? = nil, build: String = "1") -> InstalledApp {
    var app = InstalledApp(url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: id, version: "1", build: build,
                           feedURL: nil, isAppStore: false, lastUsed: used)
    app.lastActivity = activity
    return app
}

@Suite struct DiskMapTests {
    @Test func foldsSmallItemsIntoOneTileThatKeepsTheTotal() {
        let entries = (1...100).map { entry("/x/\($0)", Int64($0)) }
        let slots = Treemap.slots(for: entries, limit: 60)
        #expect(slots.count == 60)
        #expect(slots.map(\.weight).reduce(0, +) == Double(5050))
        #expect(slots.map(\.weight) == slots.map(\.weight).sorted(by: >))
        guard case let .smaller(count, size)? = slots.first(where: { if case .smaller = $0 { true } else { false } }) else {
            Issue.record("no folded tile")
            return
        }
        #expect(count == 41)
        #expect(size == 861)
    }

    @Test func keepsEveryItemWhenThereAreFew() {
        let slots = Treemap.slots(for: [entry("/a", 5), entry("/b", 0), entry("/c", 9)], limit: 60)
        #expect(slots.map(\.id) == ["/c", "/a"])
    }

    @Test func foldsItemsBelowTheSmallestShare() {
        let entries = [entry("/a", 9_000), entry("/b", 980), entry("/c", 15), entry("/d", 5)]
        let slots = Treemap.slots(for: entries, limit: 60, smallestShare: 0.005)
        #expect(slots.map(\.id) == ["/a", "/b", Treemap.Slot.smaller(count: 2, size: 20).id])
        #expect(slots.last == .smaller(count: 2, size: 20))
        // One small item keeps its name.
        #expect(Treemap.slots(for: Array(entries.prefix(3)), limit: 60, smallestShare: 0.005).map(\.id) == ["/a", "/b", "/c"])
        #expect(Treemap.drawnWeights(slots, smallestShare: 0.015) == [9_000, 980, 150])
    }

    @Test func decodesLargeFilesWithoutFolderFlag() throws {
        let json = #"{"path":"/x","total_size":9,"large_files":[{"name":"a.mov","path":"/x/a.mov","size":3},{"name":"b.iso","path":"/x/b.iso","size":8}]}"#
        let report = try MoleJSON.decode(DiskReport.self, from: Data(json.utf8))
        #expect(report.largeFilesBySize.map(\.name) == ["b.iso", "a.mov"])
        #expect(report.largeFilesBySize.allSatisfy { !$0.isDir })
    }
}

@Suite struct DiskSelectionTests {
    @Test func startsEmptyAndKeepsPicksFromOtherFolders() {
        var selection = DiskSelection()
        #expect(selection.isEmpty)
        let here = [entry("/a/one", 10), entry("/a/two", 20)]
        selection.replace(visible: here, with: ["/a/one"])
        selection.replace(visible: [entry("/b/three", 5)], with: ["/b/three"])
        selection.replace(visible: here, with: ["/a/two"])
        #expect(selection.paths == ["/a/two", "/b/three"])
    }

    @Test func leavesOutNestedPathsBeforeSumming() {
        var selection = DiskSelection()
        selection.replace(visible: [entry("/a", 100, isDir: true), entry("/a/b/c", 40), entry("/ab", 7)],
                          with: ["/a", "/a/b/c", "/ab"])
        #expect(selection.toMove.map(\.path) == ["/a", "/ab"])
        #expect(selection.size == 107)
    }

    @Test func forgetsMovedItemsAndWhatWasPickedInsideThem() {
        var selection = DiskSelection()
        selection.replace(visible: [entry("/a", 1), entry("/a/b", 1), entry("/ab", 1)], with: ["/a", "/a/b", "/ab"])
        selection.remove(under: ["/a"])
        #expect(selection.paths == ["/ab"])
    }

    @Test func removesAPickAndRefreshesSizes() {
        var selection = DiskSelection()
        selection.toggle(entry("/a", 1))
        selection.toggle(entry("/b", 2))
        selection.refresh(with: [entry("/a", 9)])
        #expect(selection.size == 11)
        selection.remove(["/a"])
        #expect(selection.paths == ["/b"])
    }
}

@Suite struct FolderTrailTests {
    private let root = URL(filePath: "/r")

    @Test func movesBackAndForward() {
        var trail = FolderTrail(root: root)
        trail.open(root.appending(path: "a"))
        trail.open(root.appending(path: "a/b"))
        trail.back()
        #expect(trail.current.path == "/r/a")
        trail.forward()
        #expect(trail.current.path == "/r/a/b")
        #expect(!trail.canGoForward)
    }

    @Test func aNewFolderClearsForwardAndUpIsANewMove() {
        var trail = FolderTrail(root: root)
        trail.open(root.appending(path: "a"))
        trail.back()
        trail.open(root.appending(path: "c"))
        #expect(!trail.canGoForward)
        trail.up()
        #expect(trail.folders == [root])
        #expect(!trail.canGoForward)
        trail.up()
        #expect(trail.folders == [root])
    }
}

@Suite struct TrashRefusalTests {
    @Test func refusesTopLevelFoldersAndProtectedPaths() throws {
        let sandbox = try Sandbox()
        try sandbox.file("Documents/a.txt")
        try sandbox.file("Movies/big.mov")
        let guardRail = sandbox.pathGuard
        #expect(TrashRefusal.reason(for: sandbox.home.appending(path: "Documents").path, pathGuard: guardRail, protected: []) == .protected)
        #expect(TrashRefusal.reason(for: sandbox.home.appending(path: "Movies/big.mov").path, pathGuard: guardRail, protected: []) == nil)
        #expect(TrashRefusal.reason(for: sandbox.home.appending(path: "Movies/big.mov").path, pathGuard: guardRail,
                                    protected: [sandbox.home.appending(path: "Movies").path]) == .excluded)
    }
}

@Suite struct FileUsageTests {
    @Test func takesTheLatestSignAndMarksAYearOfRest() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let old = now.addingTimeInterval(-400 * 86_400), recent = now.addingTimeInterval(-10 * 86_400)
        #expect(FileUsage.lastUsed(opened: old, modified: recent, added: nil) == recent)
        #expect(FileUsage.lastUsed(opened: nil, modified: nil, added: nil) == nil)
        #expect(FileUsage.isUnused(lastUsed: old, now: now))
        #expect(!FileUsage.isUnused(lastUsed: recent, now: now))
        #expect(!FileUsage.isUnused(lastUsed: nil, now: now))
    }
}

@Suite struct AppLastSeenTests {
    @Test func fallsBackToActivityAndCountsItForUsage() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let old = now.addingTimeInterval(-300 * 86_400)
        #expect(app("A", used: old).lastSeen == .opened(old))
        #expect(app("A", activity: old).lastSeen == .activity(old))
        #expect(app("A", activity: old).usage(isRunning: false, now: now) == .unused)
        #expect(app("A").usage(isRunning: false, now: now) == .unknown)
        #expect(app("A").usage(isRunning: true, now: now) == .recent)
        var tools = app("A", activity: old)
        tools.traits = [.developerTools]
        #expect(tools.usage(isRunning: false, now: now) == .recent)
    }

    @Test func readsTheNewestChangeToTheAppsOwnData() throws {
        let sandbox = try Sandbox()
        let library = sandbox.home.appending(path: "Library")
        let older = Date(timeIntervalSince1970: 1_000_000), newer = Date(timeIntervalSince1970: 2_000_000)
        for (path, date) in [("Preferences/org.x.plist", older), ("HTTPStorages/org.x", newer)] {
            let url = try sandbox.file("Library/" + path)
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        }
        #expect(AppCatalog(folders: [], library: library).latestActivity(of: "org.x") == newer)
        #expect(AppCatalog(folders: [], library: library).latestActivity(of: "org.none") == nil)
    }
}

@Suite struct AppCautionTests {
    @Test func marksSensitiveAndLargeData() {
        var browser = app("Browser", id: "org.example.browser")
        browser.traits = [.browser]
        #expect(browser.caution(forDataOfSize: 10) == .browser)
        #expect(app("Vault", id: "com.1password.1password").caution(forDataOfSize: 10) == .passwordManager)
        #expect(app("VM", id: "com.parallels.desktop.console").caution(forDataOfSize: 10) == .virtualMachine)
        #expect(app("Editor").caution(forDataOfSize: 2_000_000_000) == .large)
        #expect(app("Editor").caution(forDataOfSize: 1_000_000_000) == nil)
    }

    @Test func leftoversCarryTheCaution() async throws {
        let sandbox = try Sandbox()
        try sandbox.file("Library/Containers/org.example.browser/x")
        var browser = app("Browser", id: "org.example.browser")
        browser.traits = [.browser]
        let found = await AppCatalog(folders: [], library: sandbox.home.appending(path: "Library")).leftovers(of: browser, installed: [browser])
        #expect(found.items.map(\.caution) == [.browser])
    }

    @Test func saysWhyAppleAppsAreNotSearched() async {
        let found = await AppCatalog(folders: [], library: URL(filePath: "/nonexistent")).leftovers(of: app("Xcode", id: "com.apple.dt.Xcode"), installed: [])
        #expect(found.skipped == .appleApp)
        #expect(found.items.isEmpty)
    }
}

@Suite struct AppListingTests {
    private func sample() -> [InstalledApp] {
        var a = app("a", activity: Date(timeIntervalSince1970: 300)), b = app("B", used: Date(timeIntervalSince1970: 100)), c = app("c")
        a.installed = Date(timeIntervalSince1970: 5)
        b.installed = nil
        c.installed = Date(timeIntervalSince1970: 1)
        return [a, b, c]
    }

    @Test func sortsInBothDirectionsWithUnknownLast() {
        let sizes = ["/Applications/a.app": Int64(3), "/Applications/B.app": 9]
        func names(_ order: AppOrder, _ ascending: Bool) -> [String] {
            AppListing.sorted(sample(), by: order, ascending: ascending) { sizes[$0.id] }.map(\.name)
        }
        #expect(names(.name, true) == ["a", "B", "c"])
        #expect(names(.name, false) == ["c", "B", "a"])
        #expect(names(.size, false) == ["B", "a", "c"])
        #expect(names(.lastUsed, true) == ["B", "a", "c"])
        #expect(names(.installed, false) == ["a", "c", "B"])
    }

    @Test func filtersByUseAndSource() {
        var brewed = app("Brewed"), external = app("Ext")
        brewed.cask = "brewed"
        external.isExternal = true
        #expect(AppFilter.homebrew.matches(brewed, isRunning: false))
        #expect(!AppFilter.homebrew.matches(external, isRunning: false))
        #expect(AppFilter.otherDisks.matches(external, isRunning: false))
        #expect(AppFilter.openNow.matches(brewed, isRunning: true))
        #expect(!AppFilter.unused.matches(brewed, isRunning: true))
        #expect(AppFilter.unused.matches(brewed, isRunning: false))
    }

    @Test func keysTheCacheByVersionAndBuild() {
        #expect(app("A").cacheKey == app("A").cacheKey)
        #expect(app("A").cacheKey != app("A", build: "2").cacheKey)
    }
}

@MainActor @Suite struct AppQuitTests {
    @Test func waitsUntilEveryAppHasQuit() async {
        var open: Set<String> = ["a", "b"]
        var terminated: [String] = [], sleeps = 0
        let stillOpen = await AppQuit.quit(["a", "b"], terminate: { terminated.append($0) }, isOpen: { open.contains($0) },
                                           sleep: { _ in
            sleeps += 1
            if sleeps == 1 { open.remove("a") }
            if sleeps == 3 { open.remove("b") }
        })
        #expect(stillOpen.isEmpty)
        #expect(terminated == ["a", "b"])
        #expect(sleeps == 3)
    }

    @Test func givesUpAfterTheTimeoutAndNamesWhatStayed() async {
        var sleeps = 0
        let stillOpen = await AppQuit.quit(["stuck", "gone"], terminate: { _ in }, isOpen: { $0 == "stuck" }, sleep: { _ in sleeps += 1 })
        #expect(stillOpen == ["stuck"])
        #expect(sleeps == 40)
    }

    @Test func doesNotTerminateAppsThatAreNotOpen() async {
        var terminated: [String] = []
        _ = await AppQuit.quit(["closed"], terminate: { terminated.append($0) }, isOpen: { _ in false }, sleep: { _ in })
        #expect(terminated.isEmpty)
    }
}

@Suite struct AppBlockerTests {
    @Test func reportsLockedAndUnwritable() throws {
        let sandbox = try Sandbox()
        let locked = try sandbox.file("a/locked"), plain = try sandbox.file("a/plain")
        #expect(AppBlocker.check(plain) == nil)
        chflags(locked.path, UInt32(UF_IMMUTABLE))
        #expect(AppBlocker.check(locked) == .locked)
        chflags(locked.path, 0)
        let folder = plain.deletingLastPathComponent()
        chmod(folder.path, 0o555)
        defer { chmod(folder.path, 0o755) }
        #expect(AppBlocker.check(plain) == .notWritable)
    }
}
