// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
@testable import TidyCore

/// A throwaway home folder, so tests never touch the real one.
final class Sandbox {
    let root: URL
    let home: URL
    let apps: URL
    let pathGuard: PathGuard

    init() throws {
        root = URL.temporaryDirectory.appending(path: "MacTidyTests-\(UUID().uuidString)").resolvingSymlinksInPath()
        home = root.appending(path: "home")
        apps = root.appending(path: "Applications")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: apps, withIntermediateDirectories: true)
        pathGuard = PathGuard(home: home.path, applicationFolders: [apps.path], temporaryFolders: [])
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    @discardableResult
    func file(_ path: String, bytes: Int = 10) throws -> URL {
        let url = home.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(count: bytes).write(to: url)
        return url
    }
}
