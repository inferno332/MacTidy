// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct UninstallExplainTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    private func app(_ name: String, _ id: String) -> InstalledApp {
        .init(url: sandbox.apps.appending(path: name + ".app"), name: name, bundleID: id, version: "1", build: "1",
              feedURL: nil, isAppStore: false, lastUsed: nil)
    }

    private func systemFiles(_ app: InstalledApp) -> [String] {
        let library = sandbox.root.appending(path: "SystemLibrary").path
        return SystemFiles(library: URL(filePath: library)).paths(of: app).map { String($0.dropFirst(library.count + 1)) }
    }

    @Test func findsSystemFilesByExactIdentifier() throws {
        for path in ["LaunchDaemons/com.acme.demo.plist", "LaunchDaemons/com.acme.demo.other.plist", "Application Support/Demo/x",
                     "PrivilegedHelperTools/com.acme.helper", "PrivilegedHelperTools/com.apple.tool"] {
            try sandbox.file("../SystemLibrary/" + path)
        }
        let demo = app("Demo", "com.acme.demo")
        #expect(systemFiles(demo) == ["LaunchDaemons/com.acme.demo.plist"])
        // Helpers the app declares count too, but never Apple's or a path.
        let helpers = ["com.acme.helper": "", "com.apple.tool": "", "../Application Support/Demo": ""]
        let info = try PropertyListSerialization.data(fromPropertyList: ["SMPrivilegedExecutables": helpers], format: .xml, options: 0)
        try FileManager.default.createDirectory(at: demo.url.appending(path: "Contents"), withIntermediateDirectories: true)
        try info.write(to: demo.url.appending(path: "Contents/Info.plist"))
        #expect(systemFiles(demo) == ["LaunchDaemons/com.acme.demo.plist", "PrivilegedHelperTools/com.acme.helper"])
        #expect(systemFiles(app("X", "../../etc")).isEmpty)
    }

    @Test func findsSystemJobsThatRunFromInsideTheApp() throws {
        let demo = app("Demo", "com.acme.demo")
        let job: [String: Any] = ["Label": "com.other.name", "ProgramArguments": [demo.url.path + "/Contents/Resources/daemon"]]
        let other: [String: Any] = ["Label": "com.other.two", "Program": demo.url.path + " Two.app/daemon"]
        for (name, plist) in [("com.other.name", job), ("com.other.two", other)] {
            let file = try sandbox.file("../SystemLibrary/LaunchDaemons/\(name).plist")
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: file)
        }
        #expect(systemFiles(demo) == ["LaunchDaemons/com.other.name.plist"])
    }

    @Test func searchesBothNamesAndTheIdentifier() {
        var demo = app("Demo", "com.acme.demo")
        demo.localizedName = "Bản thử"
        #expect(demo.displayName == "Bản thử")
        #expect(demo.matches("ban thu") && demo.matches("demo") && demo.matches("acme"))
        #expect(!demo.matches("other"))
    }

    /// Second line of defence, should a system file ever end up in a request.
    @Test func systemFilesAreRefusedForEveryPurpose() {
        for purpose in [PathGuard.Purpose.cache, .userFile, .leftover, .app] {
            #expect(throws: PathRejection.outsideAllowedArea) { try PathGuard().validate("/Library/Preferences", for: purpose) }
        }
    }

    @Test func saysWhatDataIsAndWhyItMatched() async throws {
        for path in ["Caches/com.acme.demo/x", "Application Support/Demo/x", "Group Containers/T1.com.acme.demo/x"] {
            try sandbox.file("Library/" + path)
        }
        let demo = app("Demo", "com.acme.demo")
        let catalog = AppCatalog(folders: [], library: sandbox.home.appending(path: "Library"))
        let found = await catalog.leftovers(of: demo, installed: [demo]).items
        #expect(found.map(\.kind) == [.cache, .supportFiles, .sharedContainer])
        #expect(found.map(\.reason) == [.identifier, .name, .relatedIdentifier])
        #expect(found.map(\.isCertain) == [true, false, false])
        let withCopy = await catalog.leftovers(of: demo, installed: [demo, app("Demo 2", "com.acme.demo")]).items
        #expect(withCopy.first?.reason == .otherCopy)
    }

    @Test func offersHomebrewOnlyWhenEveryAppOfACaskIsGone() throws {
        let room = sandbox.root.appending(path: "Caskroom"), files = FileManager.default
        for (cask, name) in [("pair", "One"), ("pair", "Two"), ("solo", "Three")] {
            let folder = room.appending(path: cask + "/1.0")
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            let target = sandbox.apps.appending(path: name + ".app")
            try files.createDirectory(at: target, withIntermediateDirectories: true)
            try files.createSymbolicLink(at: folder.appending(path: name + ".app"), withDestinationURL: target)
        }
        try files.createSymbolicLink(at: room.appending(path: "alias"), withDestinationURL: room.appending(path: "solo"))
        let record = HomebrewRecord(caskrooms: [room])
        let path = sandbox.apps.path
        #expect(record.casks() == [path + "/One.app": "pair", path + "/Two.app": "pair", path + "/Three.app": "solo"])
        #expect(record.stale(["pair", "solo"]).isEmpty)
        for name in ["One", "Three"] { try files.removeItem(at: sandbox.apps.appending(path: name + ".app")) }
        #expect(record.stale(["pair", "solo"]) == ["solo"])
    }

    @Test func theCommandHoldsOnlyPlainCaskNames() {
        #expect(HomebrewRecord.uninstallCommand(["a-b", "font@1"]) == "brew uninstall --cask --force a-b font@1")
        #expect(HomebrewRecord.uninstallCommand(["x; rm -rf ~", "--zap", "$(a)"]) == nil)
        #expect(HomebrewRecord.uninstallCommand([]) == nil)
    }

    @Test func alwaysSkipIsSortedByName() {
        #expect(ProtectedPaths.byName(["/a/z", "/z/B", "/y/a", "/b/z"]) == ["/y/a", "/z/B", "/a/z", "/b/z"])
    }
}
