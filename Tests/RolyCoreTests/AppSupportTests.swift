// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct AppSupportTests {
    @Test func migratesLegacyFolderWhenRolyFolderIsMissing() throws {
        let sandbox = try Sandbox()
        let base = sandbox.root.appending(path: "AppSupport")
        let legacy = base.appending(path: AppSupport.legacyFolderName)
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
        let saved = legacy.appending(path: "history.json")
        try Data("[]".utf8).write(to: saved)

        AppSupport.migrateLegacyIfNeeded(in: base)

        let migrated = base.appending(path: AppSupport.folderName).appending(path: "history.json")
        #expect(FileManager.default.fileExists(atPath: migrated.path))
        #expect(!FileManager.default.fileExists(atPath: legacy.path))
    }

    @Test func keepsExistingRolyFolderUntouchedWhenBothExist() throws {
        let sandbox = try Sandbox()
        let base = sandbox.root.appending(path: "AppSupport")
        let legacy = base.appending(path: AppSupport.legacyFolderName)
        let current = base.appending(path: AppSupport.folderName)
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: current, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: legacy.appending(path: "history.json"))
        try Data("new".utf8).write(to: current.appending(path: "history.json"))

        AppSupport.migrateLegacyIfNeeded(in: base)

        let contents = try String(contentsOf: current.appending(path: "history.json"), encoding: .utf8)
        #expect(contents == "new")
        #expect(FileManager.default.fileExists(atPath: legacy.path))
    }
}
