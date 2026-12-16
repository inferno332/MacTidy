// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct MaintenanceFindTests {
    private let dryRun = """
    Optimize
    ➤ DNS & Spotlight Check
      → DNS cache flushed
      → Spotlight index verified

    ➤ Broken Config Repair
      → All preference files valid

    ➤ Database Optimization
      ◎ Close these apps before database optimization: Messages

    ➤ Periodic Maintenance
      → Periodic maintenance skipped (not available on this macOS version)

    ➤ Prevent Finder .DS_Store
      → .DS_Store prevention enabled on network & USB volumes
    ======================================================================
    Dry Run Complete, No Changes Made
    """

    @Test func theCheckNeverRunsOptimizeForReal() {
        #expect(OptimizeCheck.arguments == ["optimize", "--dry-run"])
    }

    @Test func sortsTheDryRunIntoThreeVerdicts() {
        let check = OptimizeCheck.parse(dryRun)
        #expect(check.sections.count == 5)
        #expect(check.sections(.worthDoing).map(\.title) == ["DNS & Spotlight Check", "Prevent Finder .DS_Store"])
        #expect(check.sections(.fine).map(\.title) == ["Broken Config Repair"])
        #expect(check.sections(.notAvailable).map(\.title) == ["Database Optimization", "Periodic Maintenance"])
    }

    @Test(arguments: [("Quarantine database already clean", OptimizeCheck.Verdict.fine), ("Knowledge database cleaned (was 60 MB)", .worthDoing),
                      (".DS_Store prevention already enabled on network & USB volumes", .fine)])
    func tellsSettledFromPlanned(line: String, verdict: OptimizeCheck.Verdict) {
        #expect(OptimizeCheck.Section(title: "Check", lines: [line]).verdict == verdict)
    }

    @Test func findsOnlyOldSavedStates() throws {
        let sandbox = try Sandbox()
        let old = try sandbox.file("Library/Saved Application State/com.old.app.savedState/windows.plist")
        let recent = try sandbox.file("Library/Saved Application State/com.new.app.savedState/windows.plist")
        let longAgo = Date.now.addingTimeInterval(-40 * 86_400)
        for url in [old, old.deletingLastPathComponent()] {
            try FileManager.default.setAttributes([.modificationDate: longAgo], ofItemAtPath: url.path)
        }
        _ = recent
        let found = MaintenanceFinds.staleSavedStates(library: sandbox.home.appending(path: "Library"))
        #expect(found.map(\.name) == ["com.old.app.savedState"])
        let request = try #require(found.first?.request)
        #expect(throws: Never.self) { try sandbox.pathGuard.validate(request.path, for: request.purpose) }
    }

    @Test func listsBrokenPreferencesButNotAppleOrValidOnes() throws {
        let sandbox = try Sandbox()
        let valid = try PropertyListSerialization.data(fromPropertyList: ["a": 1], format: .binary, options: 0)
        try valid.write(to: try sandbox.file("Library/Preferences/com.ok.app.plist"))
        try sandbox.file("Library/Preferences/com.broken.app.plist")
        try sandbox.file("Library/Preferences/com.apple.broken.plist")
        let found = MaintenanceFinds.brokenPreferences(library: sandbox.home.appending(path: "Library"))
        #expect(found.map(\.name) == ["com.broken.app.plist"])
        let request = try #require(found.first?.request)
        #expect(throws: Never.self) { try sandbox.pathGuard.validate(request.path, for: request.purpose) }
    }

    private func imageList() throws -> Data {
        let images: [[String: Any]] = [
            ["image-path": "/Users/me/Downloads/App.dmg", "system-entities": [
                ["dev-entry": "/dev/disk4s1", "mount-point": "/Volumes/App"], ["dev-entry": "/dev/disk4"]]],
            ["image-path": "/System/Library/Cryptex/os.dmg", "system-entities": [
                ["dev-entry": "/dev/disk5s1", "mount-point": "/private/var/run/os"]]],
            ["image-path": "/Users/me/Notes.sparsebundle", "system-entities": [
                ["dev-entry": "/dev/disk6", "mount-point": "/Volumes/Notes"]]],
        ]
        return try PropertyListSerialization.data(fromPropertyList: ["images": images], format: .xml, options: 0)
    }

    @Test func readsMountedInstallerImages() throws {
        let images = DiskImages.parse(try imageList())
        #expect(images.map(\.name) == ["App.dmg"])
        #expect(images.first?.device == "/dev/disk4")
    }

    @Test func ejectingIsNeverForced() throws {
        let image = try #require(DiskImages.parse(try imageList()).first)
        #expect(DiskImages.ejectArguments(image) == ["detach", "/dev/disk4"])
    }

    @Test func anImageInUseIsNotOffered() async throws {
        let list = try imageList()
        let busy: DiskImages.Runner = { tool, _ in tool.lastPathComponent == "hdiutil" ? list : Data("123\n".utf8) }
        let quiet: DiskImages.Runner = { tool, _ in
            if tool.lastPathComponent == "hdiutil" { return list }
            throw CommandError.failed(command: "lsof", code: 1, message: "")
        }
        let broken: DiskImages.Runner = { tool, _ in
            if tool.lastPathComponent == "hdiutil" { return list }
            throw CommandError.failed(command: "lsof", code: 2, message: "boom")
        }
        #expect(try await DiskImages.idle(using: busy).isEmpty)
        #expect(try await DiskImages.idle(using: quiet).count == 1)
        #expect(try await DiskImages.idle(using: broken).isEmpty)
    }
}
