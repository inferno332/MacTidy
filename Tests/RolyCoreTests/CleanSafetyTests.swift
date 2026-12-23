// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

/// A file that differs from what the user reviewed must stay where it is.
struct ReviewedFileTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    private func move(_ items: [CleanItem], openApp: @Sendable (RemovalRequest) -> String? = { _ in nil }) async -> RemovalResult {
        let result = await Trasher(pathGuard: sandbox.pathGuard).move(items.flatMap(\.requests).map(\.removal), openApp: openApp)
        for item in result.moved { try? FileManager.default.removeItem(at: item.trashed) }
        return result
    }

    private func item(_ url: URL, _ purpose: PathGuard.Purpose = .userFile) -> CleanItem {
        CleanItem(category: .largeFile, title: "x", location: url.path, requests: [.init(path: url.path, size: 1, purpose: purpose)])
    }

    private func setDate(_ date: Date, of url: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    /// Two equal files. The older one is kept.
    private func duplicates() throws -> (kept: URL, copy: URL, items: [CleanItem]) {
        let kept = try sandbox.file("Movies/kept-\(UUID().uuidString).mov"), copy = try sandbox.file("Movies/copy-\(UUID().uuidString).mov")
        try FileManager.default.setAttributes([.creationDate: Date.now.addingTimeInterval(-900)], ofItemAtPath: kept.path)
        let result = DuplicateFinder(home: sandbox.home.path).group([copy.path, kept.path])
        #expect(result.kept == [kept.path])
        return (kept, copy, result.items)
    }

    @Test func movesADuplicateWhileTheKeptCopyIsUnchanged() async throws {
        let (kept, copy, items) = try duplicates()
        #expect(await move(items).moved.map(\.original.lastPathComponent) == [copy.lastPathComponent])
        #expect(FileManager.default.fileExists(atPath: kept.path))
    }

    @Test func staysWhenTheKeptCopyIsGone() async throws {
        let (kept, copy, items) = try duplicates()
        try FileManager.default.removeItem(at: kept)
        let result = await move(items)
        #expect(result.moved.isEmpty)
        #expect(result.failures.map(\.reason) == [PathRejection.keptCopyChanged.localizedDescription])
        #expect(result.failures.map(\.kind) == [.changed])
        #expect(FileManager.default.fileExists(atPath: copy.path))
    }

    @Test func staysWhenTheKeptCopyWasEdited() async throws {
        let (kept, copy, items) = try duplicates()
        // Same size, so only the date tells.
        try Data(repeating: 1, count: 10).write(to: kept)
        #expect(await move(items).moved.isEmpty)
        #expect(FileManager.default.fileExists(atPath: copy.path))
    }

    @Test func staysWhenTheFileWasEdited() async throws {
        let file = try sandbox.file("Movies/a.mov"), item = item(file)
        try setDate(.now.addingTimeInterval(60), of: file)
        #expect(await move([item]).failures.map(\.kind) == [.changed])
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test func staysWhenTheFileWasReplacedByOneThatLooksTheSame() async throws {
        let file = try sandbox.file("Movies/a.mov"), date = Date(timeIntervalSince1970: 1_000_000)
        try setDate(date, of: file)
        let item = item(file), other = try sandbox.file("Movies/b.mov")
        try setDate(date, of: other)
        _ = try FileManager.default.replaceItemAt(file, withItemAt: other, options: .usingNewMetadataOnly)
        try setDate(date, of: file)
        #expect(await move([item]).failures.map(\.kind) == [.changed])
    }

    @Test func staysWhenTheFileAppearedAfterTheScan() async throws {
        let item = item(sandbox.home.appending(path: "Movies/a.mov"))
        try sandbox.file("Movies/a.mov")
        #expect(await move([item]).failures.map(\.kind) == [.changed])
    }

    @Test func aCacheFolderMayChangeButNotBeReplaced() async throws {
        let name = "Library/Caches/RolyTest-\(UUID().uuidString)"
        try sandbox.file(name + "/a")
        let folder = sandbox.home.appending(path: name), item = item(folder, .cache)
        try sandbox.file(name + "/new")
        try setDate(.now.addingTimeInterval(60), of: folder)
        #expect(await move([item]).moved.count == 1)

        try sandbox.file(name + "/a")
        #expect(await move([item]).failures.map(\.kind) == [.changed])
        try FileManager.default.removeItem(at: folder)
        #expect(await move([item]).failures.map(\.kind) == [.missing])
        // A file in place of the folder.
        try sandbox.file(name)
        #expect(await move([item]).failures.map(\.kind) == [.changed])
    }

    @Test func staysWhenTheAppOpenedAfterTheReview() async throws {
        let used = try sandbox.file("Library/Caches/com.example.open/x-\(UUID().uuidString)")
        let free = try sandbox.file("Library/Caches/com.example.closed/x-\(UUID().uuidString)")
        let apps = OpenApps([.init(bundleID: "com.example.open", name: "Example", canQuit: true)])
        let result = await move([item(used, .cache), item(free, .cache)]) { apps.owner(of: $0)?.name }
        #expect(result.moved.map(\.original.lastPathComponent) == [free.lastPathComponent])
        #expect(result.failures.map(\.kind) == [.inUse])
        #expect(FileManager.default.fileExists(atPath: used.path))
    }

    @Test func aFolderMadeAgainAfterTheMoveIsNotListedAsBefore() throws {
        let made = try sandbox.file("Library/Caches/made-\(UUID().uuidString)/again"), other = try sandbox.file("Library/Caches/other-\(UUID().uuidString)")
        let folder = made.deletingLastPathComponent(), gone = sandbox.home.appending(path: "gone")
        // Something is at every path but `gone`, as when an app wrote a new cache at once.
        let left = [item(folder, .cache), item(made, .cache), item(other, .cache), item(gone, .cache)].afterMoving([folder.path])
        #expect(left.map(\.location) == [other.path])
    }

    @Test func remeasuredCachesCanMoveAgain() async throws {
        let file = try sandbox.file("Library/Caches/com.example.a/x-\(UUID().uuidString)"), gone = sandbox.home.appending(path: "gone")
        let row = CleanItem(category: .appCache, title: "a", location: file.path, requests: [
            .init(path: file.path, size: 1, purpose: .cache), .init(path: gone.path, size: 1, purpose: .cache)])
        try setDate(.now.addingTimeInterval(60), of: file)
        let fresh = try #require(await row.remeasured())
        #expect(fresh.requests.map(\.path) == [file.path])
        #expect(await move([fresh]).moved.count == 1)
        #expect(await fresh.remeasured() == nil)
    }

    @Test func failuresOfTheSystemNameThePermission() {
        #expect(RemovalFailure(path: "/a", error: CocoaError(.fileWriteNoPermission)).kind == .permission)
        #expect(RemovalFailure(path: "/a", error: CocoaError(.fileWriteOutOfSpace)).kind == .other)
        #expect(RemovalFailure(path: "/a", error: PathRejection.excluded).kind == .protected)
    }
}

struct OpenAppsTests {
    private let apps = OpenApps([
        .init(bundleID: "com.example.app", name: "Example", canQuit: true), .init(bundleID: "Caches", name: "Odd", canQuit: true),
    ])

    @Test(arguments: [
        ("/u/Library/Caches/com.example.app", PathGuard.Purpose.cache, true),
        ("/u/Library/Containers/com.example.app/Data/Library/Caches/x", .cache, true),
        ("/u/Library/Caches/com.example.app.helper/x", .cache, false), ("/u/Library/Caches/Example/x", .cache, true),
        ("/u/Library/Application Support/example", .cache, true), ("/u/Library/Caches/Examples/x", .cache, false),
        ("/u/Library/Caches/Other/Example", .cache, false),
        ("/u/Library/Caches/com.example/x", .cache, false), ("/u/Movies/com.example.app/x.mov", .userFile, false),
        ("/u/Library/Preferences/com.example.app.plist", .leftover, true),
        ("/u/Library/Saved Application State/com.example.app.savedState", .leftover, true),
        ("/u/Library/Preferences/com.example.app.helper.plist", .leftover, false),
        ("/u/Library/Preferences/com.example.app.plist", .cache, false),
    ])
    func needsTheExactBundleIDOrName(path: String, purpose: PathGuard.Purpose, isOwned: Bool) {
        #expect((apps.owner(of: RemovalRequest(path: path, size: 1, purpose: purpose)) != nil) == isOwned)
    }
}

struct SkipPathTests {
    private func row(_ location: String, _ paths: [String]) -> CleanItem {
        CleanItem(category: .appCache, title: "x", location: location, requests: paths.map { .init(path: $0, size: 1, purpose: .cache) })
    }

    @Test func skipsTheFolderOfARowWithSeveralFiles() {
        let scanner = CleanScanner(home: "/u")
        func scan(_ names: [String]) -> [CleanItem] {
            scanner.caches(from: names.map { .init(section: "App caches", path: "/u/Library/Caches/" + $0, size: 1) })
        }
        let first = scan(["Foo/a", "Foo/b"])[0].skipPaths(home: "/u")
        #expect(first == ["/u/Library/Caches/Foo"])
        // The next scan finds a file that is new in the same folder.
        let second = scan(["Foo/new", "Bar/new"]).usable(listed: [], kept: [], protected: first)
        #expect(second.map(\.title) == ["Bar"])
    }

    @Test(arguments: [
        ("/u/Library/Caches", ["/u/Library/Caches/a", "/u/Library/Caches/b"]), ("/u/Library", ["/u/Library/a", "/u/Library/b"]),
        ("/u/.npm", ["/u/.npm/a", "/u/.npm/b"]), ("/u", ["/u/a", "/u/b"]), ("/private/T", ["/private/T/a", "/private/T/b"]),
        // Data of a removed app lies in several folders.
        ("/u/Library/Caches/id", ["/u/Library/Caches/id", "/u/Library/Logs/id"]),
        ("/u/Library/Caches/Foo", ["/u/Library/Caches/Foo/a"]),
    ])
    func keepsTheListedPathsWhenTheFolderHoldsMore(location: String, paths: [String]) {
        #expect(row(location, paths).skipPaths(home: "/u") == paths)
    }

    @Test func aRowInsideAListedFolderIsDropped() {
        let rows = [row("/u/a/b", ["/u/a/b/c"]), row("/u/ab", ["/u/ab"])]
        #expect(rows.usable(listed: ["/u/a"], kept: [], protected: []).map(\.location) == ["/u/ab"])
    }
}

struct InstallerTests {
    @Test func offersOnlyInstallersLeftForTwoWeeks() async throws {
        let sandbox = try Sandbox(), day = 86_400.0
        try sandbox.file("Downloads/Keka-1.4.dmg")
        let touched = try sandbox.file("Downloads/Used.pkg")
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(10 * day)], ofItemAtPath: touched.path)
        let scanner = CleanScanner(home: sandbox.home.path)
        #expect(await scanner.installers(now: .now.addingTimeInterval(13 * day)).isEmpty)
        let app = InstalledApp(url: URL(filePath: "/Applications/Keka.app"), name: "Keka", bundleID: "x.keka", version: "1", build: "1",
                               feedURL: nil, isAppStore: false, lastUsed: nil)
        let found = await scanner.installers(installed: [app], now: .now.addingTimeInterval(15 * day))
        #expect(found.map(\.title) == ["Keka-1.4.dmg"])
        #expect(found.first?.isInstalled == true)
    }

    @Test(arguments: [
        ("Firefox 120.0.1.dmg", "Firefox", true), ("googlechrome.dmg", "Google Chrome", true), ("Docker-arm64.dmg", "Docker", true),
        ("Firefox Nightly.dmg", "Firefox", false), ("1.2.dmg", "Keka", false), ("Photo Editor.pkg", "Photo", false),
    ])
    func recognisesTheInstalledApp(file: String, app: String, expected: Bool) {
        #expect(CleanScanner.isInstaller(file, for: app) == expected)
    }
}

struct SyncedFileTests {
    @Test func marksSyncedFilesAndLeavesOutSyncedProjects() async {
        func row(_ category: CleanCategory, _ path: String) -> CleanItem {
            CleanItem(category: category, title: path, location: path, requests: [.init(path: path, size: 1, purpose: .userFile)])
        }
        let rows = [row(.largeFile, "/cloud/a.mov"), row(.largeFile, "/b.mov"), row(.project, "/cloud/dist"), row(.project, "/dist")]
        let checked = await rows.checkingSync { $0.hasPrefix("/cloud") }
        #expect(checked.map(\.location) == ["/cloud/a.mov", "/b.mov", "/dist"])
        #expect(checked.map(\.isSynced) == [true, false, false])
        #expect(checked[0].keeping { _ in true }?.isSynced == true)
    }
}
