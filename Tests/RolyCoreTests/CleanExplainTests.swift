// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct ManagedItemTests {
    @Test func readsOnlyLinesWithASizeAndAPath() {
        let text = """
          → User app cache · 26 items, 4.19GB dry
          ⊙ Docker unused data · review with docker system df
          ⊙ OrbStack container data · 11.52GB · review with docker system df
          \u{1B}[33m⊙\u{1B}[0m Simulator data · 5.06GB · ~/Library/Developer/CoreSimulator/Devices
          ⊙ iOS backups · 20GB · 2025-01-02 · ~/Library/Application Support/MobileSync/Backup
          ⊙ Simulator data · 5.06GB · ~/Library/Developer/CoreSimulator/Devices
          ⊙ Odd · 1MB · /a · b
          ⊙ Build artifacts · 12 dirs, 1.38GB+ · mo purge
        """
        #expect(MolePreview.parseManaged(text, home: "/u") == [
            .init(name: "Simulator data", size: 5_060_000_000, path: "/u/Library/Developer/CoreSimulator/Devices"),
            .init(name: "iOS backups", size: 20_000_000_000, path: "/u/Library/Application Support/MobileSync/Backup"),
            .init(name: "Odd", size: 1_000_000, path: "/a · b"),
        ])
    }
}

struct MovedTotalTests {
    private func item(_ size: Int64) -> TrashedItem {
        .init(original: URL(filePath: "/a\(size)"), trashed: URL(filePath: "/t\(size)"), size: size)
    }

    @Test func countsMovesAndTakesBackRestores() throws {
        var total = MovedTotal([.init(title: "old", items: [item(5), item(6)])])
        total.add([item(10)])
        #expect(total.bytes == 21)
        total.takeBack([item(5)])
        #expect(total.bytes == 16)
        #expect(try JSONDecoder().decode(MovedTotal.self, from: JSONEncoder().encode(total)) == total)
        total.takeBack([item(99)])
        #expect(total.bytes == 0)
    }
}

struct AISessionTests {
    let sandbox: Sandbox
    init() throws { sandbox = try Sandbox() }

    private func session(_ path: String, in project: String?, daysOld: Double) throws {
        let file = try sandbox.file(path)
        if let project { try Data(#"{"type":"x"}\#n{"text":"\"cwd\":\"/no\"","cwd":"\#(project)"}"#.utf8).write(to: file) }
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-daysOld * 86_400)], ofItemAtPath: file.path)
    }

    private func rows() async -> [CleanItem] {
        await CleanScanner(home: sandbox.home.path).aiSessions().sorted { $0.title < $1.title }
    }

    @Test func takesOnlyTheTranscriptsOfCursor() async throws {
        try session(".cursor/projects/w-one/agent-transcripts/a/a.jsonl", in: nil, daysOld: 100)
        try session(".cursor/projects/w-one/agent-transcripts/b/b.jsonl", in: nil, daysOld: 1)
        try session(".cursor/projects/w-one/state/log.jsonl", in: nil, daysOld: 100)
        let rows = await rows()
        #expect(rows.map(\.title) == ["Cursor: w-one"])
        #expect(rows[0].requests.map { ($0.path as NSString).lastPathComponent } == ["a.jsonl"])
    }

    @Test func listsOneRowPerProjectWithItsDates() async throws {
        try session(".claude/projects/-w-one/a.jsonl", in: "/w/one", daysOld: 100)
        try session(".claude/projects/-w-one/a/subagents/b.jsonl", in: nil, daysOld: 70)
        try session(".claude/projects/-w-one/new.jsonl", in: "/w/one", daysOld: 1)
        try session(".claude/projects/-w-two/a.jsonl", in: nil, daysOld: 100)
        for (day, project) in [("01", "/w/one"), ("02", "/w/one"), ("03", "/x/one")] {
            try session(".codex/sessions/2026/01/\(day)/r.jsonl", in: project, daysOld: 90)
        }
        try session(".codex/sessions/2026/01/04/r.jsonl.zst", in: nil, daysOld: 90)
        let rows = await rows()
        #expect(rows.map(\.title) == ["Claude Code: -w-two", "Claude Code: /w/one", "Codex: /w/one", "Codex: /x/one", "Codex: unknown project"])
        #expect(rows.map(\.requests.count) == [1, 2, 2, 1, 1])
        #expect(Set(rows.map(\.id)).count == rows.count)
        let dates = try #require(rows[1].sessionDates)
        #expect(abs(dates.upperBound.timeIntervalSince(dates.lowerBound) - 30 * 86_400) < 5)
        // Skipping one Codex project must not skip the folder all of them share.
        #expect(rows[2].skipPaths(home: sandbox.home.path) == rows[2].requests.map(\.path))
    }

    @Test func aSessionUsedSinceTheScanStays() async throws {
        try session(".claude/projects/p/a.jsonl", in: "/w", daysOld: 100)
        try session(".claude/projects/p/b.jsonl", in: "/w", daysOld: 100)
        let row = try #require(await rows().first)
        let used = sandbox.home.appending(path: ".claude/projects/p/a.jsonl")
        try Data("more".utf8).write(to: used)
        #expect(await row.remeasured()?.requests.map { ($0.path as NSString).lastPathComponent } == ["b.jsonl"])
        let request = try #require(row.requests.first { $0.path.hasSuffix("/a.jsonl") })
        let result = await Trasher(pathGuard: sandbox.pathGuard).move([request.removal])
        #expect(result.moved.isEmpty && result.failures.map(\.kind) == [.changed])
    }

    @Test(arguments: [
        ("/u/.claude/projects/p/a.jsonl", "Claude"), ("/u/.codex/archived_sessions/a.jsonl", "Codex"),
        ("/u/.claude/worktrees/p/node_modules", nil), ("/u/projects/a.jsonl", nil),
    ])
    func anOpenToolOwnsItsSessions(path: String, owner: String?) {
        let apps = OpenApps([.init(bundleID: "com.anthropic.claudefordesktop", name: "Claude", canQuit: true),
                             .init(bundleID: "com.openai.codex", name: "Codex", canQuit: true)])
        #expect(apps.owner(of: RemovalRequest(path: path, size: 1, purpose: .userFile))?.name == owner)
        #expect(OpenApps().owner(of: RemovalRequest(path: path, size: 1, purpose: .userFile)) == nil)
    }
}

struct CleanListTests {
    @Test func writesATableThatOddNamesCannotBreak() {
        let item = CleanItem(category: .largeFile, title: "a|b\nc", location: "/x/a|b", requests: [.init(path: "/x", size: 1_000, purpose: .userFile)])
        let lines = [item].markdownTable { _ in "Large" }.split(separator: "\n")
        #expect(lines.count == 3)
        #expect(lines[1] == "| --- | --- | --- | --- |")
        #expect(lines[2].hasPrefix(#"| Large | a\|b c | /x/a\|b | "#))
    }
}
