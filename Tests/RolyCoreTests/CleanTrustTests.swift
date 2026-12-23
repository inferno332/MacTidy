// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct PackageGuardTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    @Test(arguments: [
        ("Movies/iMovie Library.imovielibrary/My Movie/Render Files/a", "iMovie Library.imovielibrary"),
        ("Movies/Cut.fcpbundle/Event/clip.mov", "Cut.fcpbundle"),
        ("Music/Music/Music Library.musiclibrary/Library.musicdb", "Music Library.musiclibrary"),
        ("Library/Application Support/Claude/vm/claudevm.bundle/rootfs.img", "claudevm.bundle"),
        ("Projects/Song.LOGICX/Media/a.wav", "Song.LOGICX"),
    ])
    func keepsPackagesWhole(path: String, package: String) throws {
        let file = try sandbox.file(path)
        #expect(TrashRefusal.reason(for: file.path, pathGuard: sandbox.pathGuard, protected: []) == .insidePackage(package))
    }

    @Test(arguments: ["Movies/iMovie Library.imovielibrary/a", "Movies/plain/a.mov"])
    func movesTheWholePackageOrAPlainFolder(_ path: String) throws {
        let folder = try sandbox.file(path).deletingLastPathComponent()
        #expect(TrashRefusal.reason(for: folder.path, pathGuard: sandbox.pathGuard, protected: []) == nil)
    }

    @Test func movesNothingOutOfAPackage() async throws {
        let file = try sandbox.file("Movies/A.imovielibrary/b")
        let result = await Trasher(pathGuard: sandbox.pathGuard).move([.init(path: file.path, size: 10, purpose: .userFile)])
        #expect(result.moved.isEmpty)
        #expect(result.failures.map(\.kind) == [.protected])
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}

struct CleanRowTextTests {
    @Test(arguments: [
        ("/u/.npm/_cacache", "npm · _cacache"), ("/u/.bun/install", "bun · install"),
        ("/u/.cache/huggingface", "huggingface"), ("/u/Library/Caches/pnpm", "pnpm"),
    ])
    func namesTheToolOfAHiddenFolder(location: String, title: String) {
        #expect(CleanScanner(home: "/u").title(location) == title)
    }

    @Test func saysThatOnlyOldExtensionsAreListed() {
        #expect(CleanScanner(home: "/u").title("/u/.vscode/extensions") != "extensions")
        #expect(CleanScanner(home: "/u").title("/u/.vscode/extensions").contains("VS Code"))
    }
}

struct ExtensionOwnerTests {
    @Test func oldExtensionsWaitUntilTheEditorQuits() {
        let path = "/u/.vscode/extensions/vue.volar-3.4.3"
        let apps = OpenApps([.init(bundleID: "com.microsoft.VSCode", name: "Code", canQuit: true)])
        #expect(apps.owner(of: RemovalRequest(path: path, size: 1, purpose: .cache))?.bundleID == "com.microsoft.VSCode")
        #expect(OpenApps().owner(of: RemovalRequest(path: path, size: 1, purpose: .cache)) == nil)
    }
}

struct CleanTotalsTests {
    private func item(_ category: CleanCategory, _ size: Int64) -> CleanItem {
        .init(category: category, title: "a", location: "/\(category)", requests: [.init(path: "/\(category)", size: size, purpose: .cache)])
    }

    @Test func countsOnlyRebuildableDataAsSafe() {
        let items = [item(.appCache, 1), item(.browser, 2), item(.developer, 4), item(.aiSession, 8), item(.largeFile, 16), item(.project, 32)]
        #expect(items.totalSize == 63)
        #expect(items.rebuildableSize == 7)
    }

    /// The page promised 14 GB and could select 4: the rest belonged to open apps.
    @Test func leavesOutWhatAnOpenAppUses() {
        func cache(_ name: String, _ size: Int64) -> CleanItem {
            let path = "/u/Library/Caches/\(name)"
            return .init(category: .appCache, title: name, location: path, requests: [.init(path: path, size: size, purpose: .cache)])
        }
        let items = [cache("com.example.open", 10), cache("com.example.closed", 4), item(.largeFile, 16)]
        let open = OpenApps([.init(bundleID: "com.example.open", name: "Example", canQuit: true)])
        #expect(items.rebuildable(whileOpen: open) == (4, 10))
        #expect(items.rebuildable(whileOpen: OpenApps()) == (14, 0))
    }
}
