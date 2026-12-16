// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct UpdateBehaviourTests {
    private func app(_ name: String, store: Bool = false, feed: Bool = false, version: String = "1.0") -> InstalledApp {
        InstalledApp(url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: "com.acme.\(name)", version: version,
                     build: version, feedURL: feed ? URL(string: "https://acme.test/\(name).xml") : nil, isAppStore: store, lastUsed: nil)
    }

    private func lookup(kind: String, version: String = "2.0", minimum: String = "13.0") -> Data {
        Data("""
        {"results":[{"version":"\(version)","trackViewUrl":"https://apps.apple.com/app/id1","kind":"\(kind)","minimumOsVersion":"\(minimum)"}]}
        """.utf8)
    }

    @Test func appStoreOffersOnlyMacVersionsThatRun() throws {
        let demo = app("Demo", store: true)
        #expect(try UpdateChecker.parseAppStore(lookup(kind: "mac-software"), for: demo, system: "14.0")?.latest == "2.0")
        #expect(try UpdateChecker.parseAppStore(lookup(kind: "software"), for: demo, system: "14.0") == nil)
        #expect(try UpdateChecker.parseAppStore(lookup(kind: "mac-software", minimum: "26.0"), for: demo, system: "14.0") == nil)
        #expect(try UpdateChecker.parseAppStore(lookup(kind: "mac-software", version: "1.0"), for: demo, system: "14.0") == nil)
    }

    @Test func offlineIsNotUpToDate() async {
        let checker = UpdateChecker { _ in throw URLError(.notConnectedToInternet) }
        let check = await checker.online(for: [app("A", store: true), app("B", feed: true), app("C")])
        #expect(check.updates.isEmpty)
        #expect(check.failed == ["A", "B"])
        #expect(check.isOffline)
        #expect(check.unchecked == 1)
    }

    @Test func oneFailureIsReportedBesideTheResults() async {
        let feed = """
        <rss xmlns:sparkle="x"><channel><item><enclosure sparkle:version="20" sparkle:shortVersionString="2.0"/></item></channel></rss>
        """
        let checker = UpdateChecker { url in
            if url.host() == "itunes.apple.com" { throw URLError(.timedOut) }
            return Data(feed.utf8)
        }
        let check = await checker.online(for: [app("A", store: true), app("B", feed: true)])
        #expect(check.updates.map(\.name) == ["B"])
        #expect(check.failed == ["A"])
        #expect(!check.isOffline)
    }

    @Test func skippingKeepsTheNextVersionVisible() throws {
        let suite = try #require(UserDefaults(suiteName: "MacTidyTests-\(UUID().uuidString)"))
        func update(_ version: String) -> AppUpdate {
            .init(name: "Demo", current: "1.0", latest: version, source: .sparkle(app: URL(filePath: "/Applications/Demo.app")))
        }
        var skipped = SkippedUpdates(defaults: suite)
        skipped.skipVersion(of: update("2.0"))
        #expect(skipped.hides(update("2.0")))
        #expect(!skipped.hides(update("2.1")))
        skipped.ignoreApp(update("2.0"))
        skipped.save(to: suite)
        let loaded = SkippedUpdates(defaults: suite)
        #expect(loaded.reason(for: update("3.0")) == .app)
        var undone = loaded
        undone.show(update("3.0"))
        #expect(!undone.hides(update("2.0")))
    }

    @Test func oldIgnoredKeyStillHidesTheApp() throws {
        let suite = try #require(UserDefaults(suiteName: "MacTidyTests-\(UUID().uuidString)"))
        let demo = AppUpdate(name: "Demo", current: "1.0", latest: "9.9", source: .sparkle(app: URL(filePath: "/Applications/Demo.app")))
        suite.set([demo.id], forKey: "ignoredUpdates")
        #expect(SkippedUpdates(defaults: suite).reason(for: demo) == .app)
    }

    @Test func explainsHomebrewErrors() {
        func failure(_ message: String) -> UpdateFailure {
            .brew(CommandError.failed(command: "brew", code: 1, message: message), command: "brew upgrade --cask demo")
        }
        #expect(failure("sudo: a terminal is required to read the password").summary.contains("administrator password"))
        #expect(failure("Error: SHA256 mismatch").summary.contains("checksum"))
        #expect(failure("curl: (28) Operation timed out").summary.contains("too long"))
        let unknown = failure("boom")
        #expect(unknown.details == "boom")
        #expect(unknown.command == "brew upgrade --cask demo")
    }
}

struct MaintenanceTests {
    @Test func restartsThatInterruptAskFirst() {
        #expect(MaintenanceTask.finder.needsConfirmation)
        #expect(MaintenanceTask.dock.needsConfirmation)
        #expect(!MaintenanceTask.dns.needsConfirmation)
        #expect(!MaintenanceTask.quickLook.needsConfirmation)
    }

    @Test func aServiceThatIsNotRunningIsNotAFailure() async throws {
        let result = try await MaintenanceTask.sharing.run { _, _ in
            throw CommandError.failed(command: "killall", code: 1, message: "No matching processes belonging to you were found")
        }
        #expect(result == .wasNotRunning)
    }

    @Test func otherErrorsStillFail() async {
        await #expect(throws: CommandError.self) {
            try await MaintenanceTask.sharing.run { _, _ in
                throw CommandError.failed(command: "killall", code: 1, message: "Operation not permitted")
            }
        }
        await #expect(throws: CommandError.self) {
            try await MaintenanceTask.dns.run { _, _ in
                throw CommandError.failed(command: "dscacheutil", code: 1, message: "No matching processes")
            }
        }
    }
}

struct AwakePolicyTests {
    @Test func pausesOnlyOnALowBattery() {
        #expect(AwakePolicy.shouldPause(percent: 20, onBattery: true))
        #expect(!AwakePolicy.shouldPause(percent: 21, onBattery: true))
        #expect(!AwakePolicy.shouldPause(percent: 5, onBattery: false))
    }

    @Test func aSavedChoiceLastsUntilItsDeadline() {
        let now = Date.now
        #expect(AwakePolicy.Session(deadline: nil).isActive(at: now))
        #expect(AwakePolicy.Session(deadline: now.addingTimeInterval(60)).isActive(at: now))
        #expect(!AwakePolicy.Session(deadline: now.addingTimeInterval(-1)).isActive(at: now))
    }

    @Test func aTimeThatPassedMeansTomorrow() throws {
        let calendar = Calendar(identifier: .gregorian)
        let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12)))
        let next = try #require(AwakePolicy.next(hour: 9, minute: 0, after: noon, calendar: calendar))
        #expect(calendar.component(.day, from: next) == 2)
    }
}
