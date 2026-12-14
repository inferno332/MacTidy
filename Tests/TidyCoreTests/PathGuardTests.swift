// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct PathGuardTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    private func rejection(_ path: String, _ purpose: PathGuard.Purpose) -> PathRejection? {
        do {
            _ = try sandbox.pathGuard.validate(path, for: purpose)
            return nil
        } catch { return error as? PathRejection }
    }

    @Test(arguments: [
        "Library/Caches/com.example/a", ".npm/_logs/x.log", ".zcompdump-Mac-5.9",
        "Library/Messages/StickerCache/abc", "Library/Messages/Caches/Previews/00",
    ])
    func allowsCaches(_ path: String) throws {
        let file = try sandbox.file(path)
        #expect(rejection(file.path, .cache) == nil)
    }

    @Test(arguments: [
        ".ssh/id_ed25519", "Library/Keychains/login.keychain-db", "Library/Mobile Documents/x/y",
        "Library/Messages/chat.db", "Library/Messages/Attachments/a/b", "Library/Mail/V10/x",
        "Pictures/My.photoslibrary/originals/1.jpg", ".config/mole/whitelist", ".Trash/old",
        // A case-insensitive disk treats these as the same folders.
        ".SSH/id_ed25519", "library/KEYCHAINS/login.keychain-db",
    ])
    func protectsSensitiveFiles(_ path: String) throws {
        let file = try sandbox.file(path)
        for purpose in [PathGuard.Purpose.cache, .userFile, .leftover] {
            #expect(rejection(file.path, purpose) != nil, "\(purpose)")
        }
    }

    @Test(arguments: ["Documents", "Library", "Library/Caches", ".config", "Projects"])
    func protectsTopLevelFolders(_ path: String) throws {
        try sandbox.file(path + "/inner/file")
        let folder = sandbox.home.appending(path: path).path
        for purpose in [PathGuard.Purpose.cache, .userFile, .leftover] {
            #expect(rejection(folder, purpose) != nil, "\(purpose)")
        }
    }

    @Test func rejectsHomeItselfAndOutsidePaths() {
        #expect(rejection(sandbox.home.path, .cache) == .outsideAllowedArea)
        #expect(rejection("/etc/hosts", .cache) == .outsideAllowedArea)
        #expect(rejection("/System/Library", .userFile) == .outsideAllowedArea)
        #expect(rejection("/", .cache) == .invalid)
        #expect(rejection("relative/path", .cache) == .invalid)
        #expect(rejection(sandbox.home.path + "/Library/Caches/../../.ssh", .cache) == .invalid)
        #expect(rejection(sandbox.home.path + "/Library/Caches/gone/x", .cache) == .missing)
    }

    @Test func linkedParentCannotLeadOutside() throws {
        let outside = sandbox.root.appending(path: "outside")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data(count: 1).write(to: outside.appending(path: "precious"))
        try sandbox.file("Library/Caches/app/x")
        let link = sandbox.home.appending(path: "Library/Caches/link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
        #expect(rejection(link.path + "/precious", .cache) == .outsideAllowedArea)
        // The link itself may go; its destination is untouched.
        #expect(try sandbox.pathGuard.validate(link.path, for: .cache).path.hasSuffix("/Library/Caches/link"))
    }

    @Test func appsMustBeBundlesInAnApplicationsFolder() throws {
        let app = sandbox.apps.appending(path: "Demo.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try sandbox.file("Documents/Fake.app/x")
        #expect(rejection(app.path, .app) == nil)
        #expect(rejection(sandbox.apps.path, .app) != nil)
        #expect(rejection(sandbox.home.path + "/Documents/Fake.app", .app) == .outsideAllowedArea)
        #expect(rejection(app.path, .cache) == .outsideAllowedArea)
    }
}
