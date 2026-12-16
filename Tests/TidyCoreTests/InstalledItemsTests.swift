// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct EmbeddedItemTests {
    @Test func findsItemsInsideApps() throws {
        let sandbox = try Sandbox()
        func plist(_ path: String, _ content: [String: Any]) throws {
            let file = try sandbox.file(path)
            try PropertyListSerialization.data(fromPropertyList: content, format: .xml, options: 0).write(to: file)
        }
        let library = "Acme.app/Contents/Library/"
        try plist(library + "LoginItems/Helper.app/Contents/Info.plist", ["CFBundleIdentifier": "com.acme.helper"])
        try plist(library + "LaunchAgents/agent.plist", ["Label": "com.acme.agent"])
        try plist(library + "LaunchDaemons/daemon.plist", ["Label": "com.acme.daemon"])
        // No label, so launchd could not run it either.
        try plist(library + "LaunchAgents/empty.plist", [:])
        try sandbox.file(library + "LaunchAgents/readme.txt")
        let items = EmbeddedItem.find(in: [sandbox.home.appending(path: "Acme.app"), sandbox.home.appending(path: "Gone.app")])
        #expect(items.map(\.label) == ["com.acme.helper", "com.acme.agent", "com.acme.daemon"])
        #expect(items.map(\.kind) == [.loginItem, .agent, .daemon])
        #expect(items[0].matches("acme help"))
        #expect(!items[0].matches("other"))
    }
}

struct HomebrewFormulaTests {
    private func receipt(_ sandbox: Sandbox, _ path: String, requested: Bool, needs: [String] = []) throws {
        let list = needs.map { #"{"full_name":"\#($0)","version":"1"}"# }.joined(separator: ",")
        let file = try sandbox.file("Cellar/\(path)/INSTALL_RECEIPT.json")
        try Data(#"{"installed_on_request":\#(requested),"runtime_dependencies":[\#(list)]}"#.utf8).write(to: file)
    }

    @Test func readsWhatWasAskedForAndWhatIsNeeded() async throws {
        let sandbox = try Sandbox()
        try receipt(sandbox, "wget/1.9", requested: true, needs: ["gettext", "some/tap/openssl@4"])
        try receipt(sandbox, "wget/1.10", requested: true, needs: ["gettext"])
        try receipt(sandbox, "gettext/1", requested: false)
        try receipt(sandbox, "openssl@4/4.0", requested: false)
        try receipt(sandbox, "orphan/2", requested: false)
        let found = await HomebrewFormula.installed(in: [sandbox.home.appending(path: "Cellar"), sandbox.home.appending(path: "None")])
        let tools = Dictionary(uniqueKeysWithValues: found.map { ($0.name, $0) })
        #expect(tools["wget"]?.version == "1.10")
        #expect(tools["wget"]?.isRequested == true)
        #expect(tools["wget"]?.uninstallCommand == "brew uninstall wget")
        #expect(tools["gettext"]?.neededBy == ["wget"])
        #expect(tools["openssl@4"]?.neededBy == ["wget"])
        // Removing it would break wget.
        #expect(tools["gettext"]?.uninstallCommand == nil)
        #expect(tools["orphan"]?.uninstallCommand == "brew uninstall orphan")
    }

    @Test func aNameIsNeverAllowedToCarryMoreCommands() async throws {
        let sandbox = try Sandbox()
        try receipt(sandbox, "bad; rm -rf x/1", requested: true)
        let found = await HomebrewFormula.installed(in: [sandbox.home.appending(path: "Cellar")])
        #expect(found.count == 1)
        #expect(found[0].uninstallCommand == nil)
    }
}

struct AppsElsewhereTests {
    private let catalog = AppCatalog(folders: [URL(filePath: "/Applications"), URL(filePath: "/u/Applications")])

    @Test(arguments: ["/u/Downloads/EVKey/EVKey.app", "/u/Desktop/Tool.app", "/u/Games/Deep/Er/Game.app"])
    func listsAppsTheUserPutThere(path: String) {
        #expect(catalog.isElsewhere(path, home: "/u"))
    }

    @Test(arguments: [
        "/u/Tool.app", "/u/Applications/Tool.app", "/Applications/Tool.app", "/u2/Downloads/Tool.app",
        "/u/Library/Application Support/Steam/Game.app", "/u/.Trash/Tool.app", "/u/Code/.build/debug/Tool.app",
        "/u/Code/dist/Tool.app", "/u/Code/DerivedData/x/Tool.app", "/u/Code/node_modules/electron/Electron.app",
        "/u/Downloads/Big.app/Contents/Helper.app", "/u/Code/App.xcarchive/Products/Tool.app",
    ])
    func leavesOutPartsAndBuildResults(path: String) {
        #expect(!catalog.isElsewhere(path, home: "/u"))
    }

    /// The rule for apps stays strict; an app elsewhere has to pass the rule for the user's files.
    @Test func movesOnlyWhereUserFilesMayMove() throws {
        let sandbox = try Sandbox()
        for path in ["Downloads/Tool.app/x", "Tool.app/x", "Library/Mail/Tool.app/x"] { try sandbox.file(path) }
        func isAllowed(_ path: String, _ purpose: PathGuard.Purpose) -> Bool {
            (try? sandbox.pathGuard.validate(sandbox.home.path + "/" + path, for: purpose)) != nil
        }
        #expect(isAllowed("Downloads/Tool.app", .userFile))
        #expect(!isAllowed("Downloads/Tool.app", .app))
        #expect(!isAllowed("Tool.app", .userFile))
        #expect(!isAllowed("Library/Mail/Tool.app", .userFile))
    }
}
