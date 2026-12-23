// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

@Suite("A job is stopped only when its launch file moves")
struct StoppedStartupJobTests {
    private actor Log {
        var calls: [[String]] = []
        func add(_ call: [String]) { calls.append(call) }
    }

    @Test("A file that stays gets its job back")
    func reloadsWhatStayed() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + "/LaunchAgents")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        for name in ["moves", "stays", "idle"] {
            try PropertyListSerialization.data(
                fromPropertyList: ["Label": "org.example.\(name)", "Program": "/nonexistent/\(name)"], format: .xml, options: 0)
                .write(to: folder.appending(path: "\(name).plist"))
        }
        let log = Log()
        let manager = StartupManager(folders: [(folder, .user)]) { arguments in
            await log.add(arguments)
            // launchd refuses to stop a job that is not loaded.
            if arguments[0] == "bootout", arguments[1].hasSuffix("idle") {
                throw CommandError.failed(command: "launchctl", code: 3, message: "No such process")
            }
            return Data()
        }
        let files = await manager.items().map(\.file)
        #expect(files.count == 3)

        let stopped = await manager.unload(before: files.map { .init(path: $0.path, size: 0, purpose: .leftover) })
        #expect(Set(stopped.map(\.label)) == ["org.example.moves", "org.example.stays"])

        let moved = try #require(files.first { $0.lastPathComponent == "moves.plist" })
        await manager.reload(stopped, except: [TrashedItem(original: moved, trashed: moved, size: 0)])
        let started = await log.calls.filter { $0[0] == "bootstrap" }
        #expect(started.count == 1)
        #expect(started.first?.last?.hasSuffix("/stays.plist") == true)
    }

    @Test("A restored launch file runs again, unless it is off or its program is missing")
    func loadsWhatCameBack() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + "/LaunchAgents")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        for (name, program) in [("back", "/bin/ls"), ("off", "/bin/ls"), ("broken", "/nonexistent/tool"), ("other", "/bin/ls")] {
            try PropertyListSerialization.data(
                fromPropertyList: ["Label": "org.example.\(name)", "Program": program, "Disabled": name == "off"], format: .xml, options: 0)
                .write(to: folder.appending(path: "\(name).plist"))
        }
        let log = Log()
        let manager = StartupManager(folders: [(folder, .user)]) { await log.add($0); return Data() }
        let restored = await manager.items().map(\.file).filter { $0.lastPathComponent != "other.plist" }
        #expect(restored.count == 3)

        await manager.load(after: restored.map { TrashedItem(original: $0, trashed: $0, size: 0) })
        let started = await log.calls.filter { $0[0] == "bootstrap" }.compactMap(\.last)
        #expect(started.map { ($0 as NSString).lastPathComponent } == ["back.plist"])
    }
}
