// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct WatcherTests {
    private func app(_ name: String, id: String? = nil, folder: String = "/Applications", external: Bool = false) -> InstalledApp {
        var app = InstalledApp(url: URL(filePath: "\(folder)/\(name).app"), name: name, bundleID: id ?? "x.\(name)", version: "1", build: "1",
                               feedURL: nil, isAppStore: false, lastUsed: nil)
        app.isExternal = external
        return app
    }

    @Test func reportsOnlyAppsThatAreReallyGone() {
        let stays = app("Stays"), gone = app("Gone"), moved = app("Moved"), unplugged = app("Far", external: true)
        var roster = AppRoster([stays, gone, moved, unplugged])
        let now = [stays, app("Moved", folder: "/Users/me/Applications")]
        #expect(roster.update(to: now) == [gone])
        // Told once.
        #expect(roster.update(to: now).isEmpty)
    }

    @Test func unreadableFoldersAreNotAMassRemoval() {
        var roster = AppRoster([app("One"), app("Two")])
        #expect(roster.update(to: []).isEmpty)
        #expect(roster.update(to: [app("One")]).map(\.name) == ["Two"])
    }

    @MainActor @Test(.timeLimit(.minutes(1))) func tellsWhenAFolderChanges() async throws {
        let sandbox = try Sandbox()
        let (changes, continuation) = AsyncStream<Void>.makeStream()
        let watcher = FolderWatcher([sandbox.apps], latency: 0.1) { continuation.yield() }
        #expect(watcher != nil)
        try FileManager.default.createDirectory(at: sandbox.apps.appending(path: "New.app"), withIntermediateDirectories: true)
        for await _ in changes { break }
        withExtendedLifetime(watcher) {}
    }

    @Test(arguments: [
        ("/Applications/Google Chrome.app/Contents/Frameworks/X.framework/Helpers/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper", "Google Chrome"),
        ("/System/Applications/FaceTime.app/Contents/MacOS/FaceTime", "FaceTime"), ("/opt/homebrew/bin/ffmpeg", "ffmpeg"),
        ("/System/Library/PrivateFrameworks/CoreSpeech.framework/corespeechd", nil),
    ]) func namesTheProgramThatRecords(path: String, name: String?) {
        #expect(CaptureUse.name(ofProgram: path) == name)
    }

    @Test func tellsAboutEachStartOnce() {
        let start = Date.now
        var alerts = CaptureAlerts(CaptureUse(microphone: ["Old"]))
        let call = CaptureUse(microphone: ["Old", "Zoom"], isCameraOn: true)
        #expect(alerts.update(call, now: start) == [.camera, .microphone(app: "Zoom")])
        #expect(alerts.update(call, now: start + 5).isEmpty)
        // A short break is the same use; a long one is not.
        #expect(alerts.update(CaptureUse(), now: start + 10).isEmpty)
        #expect(alerts.update(call, now: start + 20).isEmpty)
        #expect(alerts.update(CaptureUse(), now: start + 30).isEmpty)
        #expect(alerts.update(CaptureUse(microphone: ["Zoom"]), muted: ["Zoom"], now: start + 200).isEmpty)
        #expect(alerts.update(CaptureUse(), now: start + 210).isEmpty)
        #expect(alerts.update(CaptureUse(microphone: ["Zoom"]), now: start + 400) == [.microphone(app: "Zoom")])
    }
}
