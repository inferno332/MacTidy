// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct UpdateCoverageTests {
    private func app(_ name: String, store: Bool = false, brewed: Bool = false, electron: Bool = false) -> InstalledApp {
        var app = InstalledApp(url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: "x.\(name)", version: "1.0", build: "1",
                               feedURL: nil, isAppStore: store, lastUsed: nil)
        if brewed { app.cask = name.lowercased() }
        if electron { app.electronFeed = ElectronFeed.parse("provider: github\nowner: a\nrepo: b") }
        return app
    }

    @Test func findsTheAppThroughTheCaskroomLink() throws {
        let sandbox = try Sandbox()
        let version = sandbox.home.appending(path: "ghostty/1.0")
        try FileManager.default.createDirectory(at: version, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: version.appending(path: "Ghostty.app").path, withDestinationPath: "/Applications/Ghostty.app")
        #expect(UpdateChecker.app(ofCask: "ghostty", in: [sandbox.home]) == URL(filePath: "/Applications/Ghostty.app"))
        #expect(UpdateChecker.app(ofCask: "missing", in: [sandbox.home]) == nil)
    }

    @Test func sortsAppsIntoUpToDateAndNoSource() {
        let store = app("Store", store: true), brewed = app("Brewed", brewed: true), electron = app("Chat", electron: true)
        let bare = app("Bare"), outdated = app("Old", store: true), broken = app("Down", store: true)
        let apps = [store, brewed, electron, bare, outdated, broken]
        var check = UpdateCheck()
        check.updates = [AppUpdate(name: "Old", current: "1", latest: "2", source: .appStore(page: URL(string: "https://apps.apple.com/x")!), app: outdated.url)]
        check.failed = ["Down"]
        #expect(UpdateCoverage.upToDate(apps: apps, check: check, homebrewAnswered: true).map(\.name) == ["Store", "Brewed", "Chat"])
        #expect(UpdateCoverage.upToDate(apps: apps, check: check, homebrewAnswered: false).map(\.name) == ["Store", "Chat"])
        #expect(UpdateCoverage.withoutSource(apps: apps).map(\.name) == ["Bare"])
    }

    @Test func readsElectronFeeds() throws {
        let github = try #require(ElectronFeed.parse("provider: github\nowner: acme\nrepo: chat\nupdaterCacheDirName: chat-updater\n"))
        #expect(github.latestURL.absoluteString == "https://api.github.com/repos/acme/chat/releases/latest")
        let json = #"{"tag_name":"v2.1.0","html_url":"https://github.com/acme/chat/releases/tag/v2.1.0"}"#
        let latest = try #require(github.latest(in: Data(json.utf8)))
        #expect(latest.version == "2.1.0")
        #expect(latest.notes?.host() == "github.com")

        let generic = try #require(ElectronFeed.parse("provider: generic\nurl: 'https://updates.acme.com/mac'\n"))
        #expect(generic.latestURL.absoluteString == "https://updates.acme.com/mac/latest-mac.yml")
        #expect(generic.latest(in: Data("version: 3.0.1\nfiles:\n  - url: a.zip\n".utf8))?.version == "3.0.1")

        #expect(ElectronFeed.parse("provider: generic\nurl: http://insecure.example") == nil)
        #expect(ElectronFeed.parse("provider: github\nowner: a/../b\nrepo: c") == nil)
        #expect(ElectronFeed.parse("provider: github\nowner: a\nrepo: b\nchannel: beta") == nil)
    }
}
