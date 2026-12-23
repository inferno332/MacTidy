// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

@Suite("A startup item is checked again before it moves")
struct StillBrokenStartupTests {
    @Test("Only while its program is missing")
    func programComesBack() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let program = folder.appending(path: "helper"), file = folder.appending(path: "org.example.helper.plist")
        try PropertyListSerialization.data(
            fromPropertyList: ["Label": "org.example.helper", "Program": program.path], format: .xml, options: 0).write(to: file)

        let item = try #require(StartupManager.read(file, scope: .user, overrides: [:]))
        let manager = StartupManager(folders: [])
        #expect(item.isRemovable)
        #expect(manager.isStillBroken(item))

        try Data().write(to: program)
        #expect(item.isRemovable, "The list still has the old answer")
        #expect(!manager.isStillBroken(item))
    }

    @Test("Not when the launch file is gone")
    func fileIsGone() {
        let item = StartupItem(label: "org.example.gone", file: URL(filePath: "/nonexistent/org.example.gone.plist"), program: "/nonexistent/helper",
                               scope: .user, isEnabled: true, isProgramMissing: true)
        #expect(item.isRemovable)
        #expect(!StartupManager(folders: []).isStillBroken(item))
    }
}
