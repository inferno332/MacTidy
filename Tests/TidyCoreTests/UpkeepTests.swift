// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct PurgePathsTests {
    @Test func readsPathsAndSkipsComments() {
        let text = "# header\n\n~/Workspace\n  /Volumes/Code  \n~/Workspace\n# ~/Old\n~\n"
        #expect(PurgePaths.parse(text, home: "/Users/me") == ["/Users/me/Workspace", "/Volumes/Code", "/Users/me"])
    }

    @Test func writesWithTildeAndKeepsHeader() {
        let old = "# Mole header\n# second line\n\n~/Old\n"
        let text = PurgePaths.render(["/Users/me/Code", "/Volumes/X", "/Users/me/Code"], keeping: old, home: "/Users/me")
        #expect(text == "# Mole header\n# second line\n\n~/Code\n/Volumes/X\n")
    }

    @Test func roundTripsThroughTheFile() throws {
        let sandbox = try Sandbox()
        let store = PurgePaths(file: sandbox.root.appending(path: "config/purge_paths"), home: sandbox.home.path)
        #expect(store.read().isEmpty)
        try store.write([sandbox.home.appending(path: "Projects").path, "/tmp/x"])
        #expect(store.read() == [sandbox.home.appending(path: "Projects").path, "/tmp/x"])
        #expect(try String(contentsOf: store.file, encoding: .utf8).contains("~/Projects"))
    }
}

struct UpkeepTests {
    @Test(arguments: [("/:\n\tIndexing enabled. \n", true), ("/:\n\tIndexing disabled.\n", false), ("Error", nil)] as [(String, Bool?)])
    func readsSpotlightStatus(text: String, expected: Bool?) {
        #expect(SystemUpkeep.parseSpotlight(text) == expected)
    }

    @Test func findsTouchIDOnlyOnLiveLines() {
        #expect(SystemUpkeep.hasTouchID("# sudo_local\nauth       sufficient     pam_tid.so\n"))
        #expect(!SystemUpkeep.hasTouchID("#auth       sufficient     pam_tid.so\n"))
        #expect(!SystemUpkeep.hasTouchID("auth sufficient pam_smartcard.so\n"))
    }

    @Test func readsTouchIDFromFiles() throws {
        let sandbox = try Sandbox()
        let on = try sandbox.file("sudo_local")
        try "auth sufficient pam_tid.so\n".write(to: on, atomically: true, encoding: .utf8)
        #expect(SystemUpkeep.touchIDForSudo(files: [sandbox.home.appending(path: "missing"), on]))
        #expect(!SystemUpkeep.touchIDForSudo(files: [sandbox.home.appending(path: "missing")]))
    }

    @Test func compactsOnlyWhenWorthIt() {
        #expect(SystemUpkeep.needsCompaction(pages: 100, freePages: 5))
        #expect(!SystemUpkeep.needsCompaction(pages: 100, freePages: 4))
        #expect(!SystemUpkeep.needsCompaction(pages: 0, freePages: 0))
    }

    private func database(_ sql: String, in sandbox: Sandbox) async throws -> SystemUpkeep.Database {
        let url = sandbox.home.appending(path: "test-\(UUID().uuidString).db")
        _ = try await CommandRunner.run(SystemUpkeep.sqlite, [url.path, sql])
        return .init(path: url.path, appID: "com.example.app", appName: "Example")
    }

    @Test func compactsAFileWithFreeSpace() async throws {
        let sandbox = try Sandbox()
        let db = try await database(
            "CREATE TABLE t(x); WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM n WHERE i<2000) INSERT INTO t SELECT randomblob(500) FROM n; DELETE FROM t;",
            in: sandbox)
        let before = try FileManager.default.attributesOfItem(atPath: db.path)[.size] as! Int64
        #expect(await SystemUpkeep.compact(db, openApps: []) == .compacted)
        let after = try FileManager.default.attributesOfItem(atPath: db.path)[.size] as! Int64
        #expect(after < before)
        #expect(await SystemUpkeep.compact(db, openApps: []) == .alreadyCompact)
    }

    @Test func leavesTheFileAloneWhileItsAppIsOpen() async throws {
        let sandbox = try Sandbox()
        let db = try await database("CREATE TABLE t(x);", in: sandbox)
        #expect(await SystemUpkeep.compact(db, openApps: ["com.example.app"]) == .appOpen("Example"))
    }

    @Test func doesNotTouchAFileThatIsNotADatabase() async throws {
        let sandbox = try Sandbox()
        let file = try sandbox.file("broken.db", bytes: 4096)
        let db = SystemUpkeep.Database(path: file.path, appID: "x", appName: "X")
        let before = try Data(contentsOf: file)
        #expect(await SystemUpkeep.compact(db, openApps: []) == .failed)
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func clearsDownloadsAfterSavingACopy() async throws {
        let sandbox = try Sandbox()
        let file = sandbox.home.appending(path: "Quarantine")
        _ = try await CommandRunner.run(SystemUpkeep.sqlite, [file.path, "CREATE TABLE LSQuarantineEvent(x); INSERT INTO LSQuarantineEvent VALUES (1),(2);"])
        #expect(await SystemUpkeep.downloadCount(file: file) == 2)

        var saved: [URL] = []
        try await SystemUpkeep.clearDownloadHistory(file: file) { copy in
            let kept = sandbox.root.appending(path: copy.lastPathComponent)
            try FileManager.default.moveItem(at: copy, to: kept)
            saved.append(kept)
        }
        #expect(await SystemUpkeep.downloadCount(file: file) == 0)
        #expect(saved.count == 1)
        #expect(await SystemUpkeep.downloadCount(file: saved[0]) == 2)
    }

    @Test func keepsTheHistoryWhenTheCopyFails() async throws {
        let sandbox = try Sandbox()
        let file = sandbox.home.appending(path: "Quarantine")
        _ = try await CommandRunner.run(SystemUpkeep.sqlite, [file.path, "CREATE TABLE LSQuarantineEvent(x); INSERT INTO LSQuarantineEvent VALUES (1);"])
        await #expect(throws: CocoaError.self) {
            try await SystemUpkeep.clearDownloadHistory(file: file) { _ in throw CocoaError(.fileWriteNoPermission) }
        }
        #expect(await SystemUpkeep.downloadCount(file: file) == 1)
    }
}

struct MaintenanceGroupingTests {
    @Test func restartsAreTheTasksThatInterruptOrRestartAService() {
        let restarts = MaintenanceTask.allCases.filter(\.isRestart)
        #expect(Set(restarts) == [.clipboard, .inputMenu, .controlCenter, .notifications, .finder, .dock])
        // Every task that asks first is in the menu, so none loses its question.
        let asking = MaintenanceTask.allCases.filter(\.needsConfirmation)
        #expect(asking.filter { !$0.isRestart }.isEmpty)
    }
}
