// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import Foundation
import Testing
@testable import TidyCore

struct ScannerTests {
    @Test func parsesCleanListAndDropsNestedEntries() {
        let text = """
        # header
        === User essentials ===
        /u/Library/Caches/A  # 334.1MB
        /u/Library/Caches/A/inner  # 4KB, counted under /u/Library/Caches/A
        /u/Library/Caches/A2  # size unknown
        === Developer tools ===
        /u/odd  # name/x  # 546B
        """
        #expect(MolePreview.parseCleanList(text) == [
            .init(section: "User essentials", path: "/u/Library/Caches/A", size: 334_100_000),
            .init(section: "User essentials", path: "/u/Library/Caches/A2", size: 0),
            .init(section: "Developer tools", path: "/u/odd  # name/x", size: 546),
        ])
    }

    @Test func parsesPurgeOutput() {
        let text = "\u{1B}[32m✓\u{1B}[0m [DRY RUN] ~/w/a, b/node_modules, 1.38GB\nWould free: 1GB, 2\n"
        #expect(MolePreview.parsePurge(text, home: "/u") == [
            .init(section: "Project", path: "/u/w/a, b/node_modules", size: 1_380_000_000),
        ])
    }

    @Test func groupsCachesAndSkipsTrash() throws {
        let entries: [PreviewEntry] = [
            .init(section: "App caches", path: "/u/Library/Caches/Foo/a", size: 1),
            .init(section: "App caches", path: "/u/Library/Caches/Foo/b", size: 2),
            .init(section: "User essentials", path: "/u/.Trash/old", size: 9),
        ]
        let items = CleanScanner(home: "/u").caches(from: entries)
        let item = try #require(items.first)
        #expect(items.count == 1)
        #expect(item.title == "Foo")
        #expect(item.size == 3)
        #expect(item.requests.count == 2)
    }

    @Test func oldSessionsOnlyIncludeSessionFiles() async throws {
        let sandbox = try Sandbox()
        let old = Date.now.addingTimeInterval(-100 * 86_400)
        for (path, isOld) in [("p/old.jsonl", true), ("p/new.jsonl", false), ("p/memory/MEMORY.md", true)] {
            let file = try sandbox.file(".claude/projects/" + path)
            if isOld { try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file.path) }
        }
        let items = await CleanScanner(home: sandbox.home.path).aiSessions()
        #expect(items.flatMap(\.requests).map { ($0.path as NSString).lastPathComponent } == ["old.jsonl"])
    }

    @Test func leftoversSeparateCertainFromPossible() async throws {
        let sandbox = try Sandbox()
        for path in ["Caches/com.acme.demo/x", "Containers/com.acme.demo.helper/x", "Application Support/Demo/x",
                     "Containers/com.acme.demo.other/x", "Caches/com.acme.unrelated/x"] {
            try sandbox.file("Library/" + path)
        }
        func app(_ name: String, _ id: String) -> InstalledApp {
            .init(url: sandbox.apps.appending(path: name + ".app"), name: name, bundleID: id, version: "1",
                  build: "1", feedURL: nil, isAppStore: false, lastUsed: nil)
        }
        let demo = app("Demo", "com.acme.demo"), other = app("Other", "com.acme.demo.other")
        let catalog = AppCatalog(folders: [], library: sandbox.home.appending(path: "Library"))
        let found = await catalog.leftovers(of: demo, installed: [demo, other])
        let names = Dictionary(uniqueKeysWithValues: found.map { (($0.path as NSString).lastPathComponent, $0.isCertain) })
        #expect(names == ["com.acme.demo": true, "com.acme.demo.helper": false, "Demo": false])

        // A second copy still uses the data, so nothing is certain any more.
        let copy = app("Demo 2", "com.acme.demo")
        #expect(await catalog.leftovers(of: demo, installed: [demo, copy]).allSatisfy { !$0.isCertain })
        // An identifier is never allowed to act as a path.
        #expect(await catalog.leftovers(of: app("X", "../../Documents"), installed: []).isEmpty)
    }

    @Test func readsStartupItems() throws {
        let sandbox = try Sandbox()
        let file = try sandbox.file("a.plist")
        let plist: [String: Any] = ["Label": "com.acme.agent", "ProgramArguments": ["/missing/tool", "-x"]]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: file)
        let disabled = StartupManager.parseDisabled("\t\t\"com.acme.agent\" => disabled\n\t\t\"b\" => enabled\n")
        #expect(disabled == ["com.acme.agent"])
        let item = try #require(StartupManager.read(file, scope: .user, disabled: disabled))
        #expect(!item.isEnabled)
        #expect(item.isProgramMissing)
        #expect(item.displayName == "com.acme.agent")
    }

    @Test func namesStartupItemAfterOutermostApp() {
        let item = StartupItem(label: "com.acme.helper", file: URL(filePath: "/a.plist"),
                               program: "/Applications/Acme Pro.app/Contents/Helpers/Wake.app/Contents/MacOS/wake",
                               scope: .user, isEnabled: true, isProgramMissing: false)
        #expect(item.displayName == "Acme Pro")
        #expect(item.appURL?.path == "/Applications/Acme Pro.app")
    }
}

struct UpdateTests {
    @Test(arguments: [
        ("1.10", "1.9", true), ("1.0", "1.0.0", false), ("2.0-beta", "2.0", false), ("1.2", "1.3", false), ("", "1", false),
    ])
    func comparesVersions(new: String, old: String, expected: Bool) {
        #expect(Version.isNewer(new, than: old) == expected)
    }

    @Test func appcastPicksNewestStableCompatibleRelease() {
        let xml = """
        <rss xmlns:sparkle="x"><channel>
        <item><sparkle:version>30</sparkle:version><sparkle:channel>beta</sparkle:channel></item>
        <item><sparkle:version>25</sparkle:version><sparkle:minimumSystemVersion>99.0</sparkle:minimumSystemVersion></item>
        <item><enclosure sparkle:version="20" sparkle:shortVersionString="2.0"/>
          <sparkle:deltas><enclosure sparkle:version="99"/></sparkle:deltas></item>
        <item><enclosure sparkle:version="10" sparkle:shortVersionString="1.0"/></item>
        </channel></rss>
        """
        #expect(Appcast.latest(in: Data(xml.utf8), system: "14.0") == .init(build: "20", display: "2.0"))
    }

    @Test func parsesBrewOutdated() throws {
        let json = #"{"formulae":[{"name":"a","installed_versions":["1"],"current_version":"2","pinned":true}],"casks":[{"name":"c","installed_versions":["1.0,abc"],"current_version":"1.1,def"}]}"#
        let updates = try UpdateChecker.parseBrew(Data(json.utf8))
        #expect(updates == [.init(name: "c", current: "1.0", latest: "1.1", source: .homebrew(name: "c", isCask: true))])
    }
}

struct UpdateMergeTests {
    private func app(_ name: String) -> InstalledApp {
        .init(url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: "x", version: "1", build: "1",
              feedURL: nil, isAppStore: false, lastUsed: nil)
    }
    private func brew(_ name: String, isCask: Bool) -> AppUpdate {
        .init(name: name, current: "1", latest: "2", source: .homebrew(name: name, isCask: isCask))
    }

    @Test func dropsCaskTheAppAlreadyReports() {
        let both = app("Updatest"), caskOnly = app("MongoDB Compass")
        let online = AppUpdate(name: "Updatest", current: "3", latest: "4", source: .sparkle(app: both.url), app: both.url)
        let merged = UpdateChecker.merge(
            online: [online],
            homebrew: [brew("updatest", isCask: true), brew("mongodb-compass", isCask: true),
                       brew("unknown", isCask: true), brew("updatest", isCask: false)],
            apps: [both, caskOnly])
        // The command-line tool only shares a name with the app, so it stays.
        #expect(merged.map(\.name) == ["Updatest", "MongoDB Compass", "unknown", "updatest"])
        #expect(merged[1].app == caskOnly.url)
        #expect(merged[1].source == .homebrew(name: "mongodb-compass", isCask: true))
    }
}

struct TreemapTests {
    @Test func areasMatchWeightsWithoutOverlap() {
        let bounds = CGRect(x: 10, y: 20, width: 300, height: 200)
        let weights: [Double] = [60, 30, 20, 10, 5, 1, 0]
        let tiles = Treemap.layout(weights, in: bounds)
        let total = weights.reduce(0, +)
        for (weight, tile) in zip(weights, tiles) {
            #expect(abs(tile.width * tile.height - weight / total * 60_000) < 0.01)
            if weight > 0 { #expect(bounds.insetBy(dx: -0.01, dy: -0.01).contains(tile)) }
        }
        for (index, tile) in tiles.enumerated() {
            for other in tiles[(index + 1)...] {
                let shared = tile.intersection(other)
                #expect(shared.isNull || shared.width * shared.height < 0.01)
            }
        }
    }

    @Test func handlesEmptyInput() {
        #expect(Treemap.layout([], in: CGRect(x: 0, y: 0, width: 1, height: 1)).isEmpty)
        #expect(Treemap.layout([0], in: CGRect(x: 0, y: 0, width: 1, height: 1)) == [.zero])
    }
}
