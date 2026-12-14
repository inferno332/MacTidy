// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct OrphanTests {
    @Test func findsOnlyOldDataOfUnknownVendors() async throws {
        let sandbox = try Sandbox()
        let old = Date.now.addingTimeInterval(-90 * 86_400)
        func add(_ path: String, isOld: Bool = true) throws {
            let file = try sandbox.file("Library/" + path)
            if isOld { try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file.path) }
        }
        try add("Preferences/com.gone.editor.plist")
        try add("Preferences/com.acme.helper.plist")
        try add("Preferences/com.apple.thing.plist")
        try add("Preferences/com.fresh.tool.plist", isOld: false)
        try add("Preferences/com.known.elsewhere.plist")
        try add("Preferences/notes.plist")
        let app = InstalledApp(url: URL(filePath: "/Applications/Acme.app"), name: "Acme", bundleID: "com.acme.app",
                               version: "1", build: "1", feedURL: nil, isAppStore: false, lastUsed: nil)
        let scanner = OrphanScanner(library: sandbox.home.appending(path: "Library")) { $0 == "com.known.elsewhere" }
        let items = await scanner.scan(installed: [app])
        #expect(items.map(\.title) == ["com.gone.editor"])
        #expect(items.first?.requests.map(\.purpose) == [.leftover])
    }

    @Test func oneRecentFileKeepsTheWholeGroup() async throws {
        let sandbox = try Sandbox()
        let file = try sandbox.file("Library/Preferences/com.gone.editor.plist")
        try FileManager.default.setAttributes([.modificationDate: Date.distantPast], ofItemAtPath: file.path)
        try sandbox.file("Library/Caches/com.gone.editor/data")
        let scanner = OrphanScanner(library: sandbox.home.appending(path: "Library")) { _ in false }
        #expect(await scanner.scan(installed: []).isEmpty)
    }
}

struct ProtectedPathTests {
    @Test(arguments: [
        ("/u/a", true), ("/u/A/b", true), ("/u", true), ("/u/ab", false), ("/u/c", false),
    ])
    func blocksItemChildrenAndParents(path: String, expected: Bool) {
        #expect(ProtectedPaths.blocks(path, ["/u/a"]) == expected)
    }

    @Test func trasherLeavesProtectedFiles() async throws {
        let sandbox = try Sandbox()
        let file = try sandbox.file("work/keep.txt")
        let trasher = Trasher(pathGuard: sandbox.pathGuard, protected: [sandbox.home.path + "/work"])
        let result = await trasher.move([.init(path: file.path, size: 1, purpose: .userFile)])
        #expect(result.moved.isEmpty)
        #expect(result.failures.map(\.reason) == [PathRejection.excluded.localizedDescription])
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}

struct ProcessTests {
    @Test func parsesNamesWithSpaces() throws {
        let uid = getuid()
        let text = "  12   1 \(uid)   1.5   2048 /Applications/My App.app/Contents/MacOS/My App\n 1 0 0 0.0 10 /sbin/launchd\nbad line\n"
        let list = ProcessList.parse(text)
        #expect(list.map(\.pid) == [12, 1])
        #expect(list[0].name == "My App")
        #expect(list[0].memory == 2_097_152)
        #expect(list[0].appURL?.lastPathComponent == "My App.app")
        #expect(list.map(\.canStop) == [true, false])
    }

    @Test func refusesSystemAndForeignProcesses() {
        let system = RunningProcess(pid: 999_999, owner: getuid(), cpu: 0, memory: 0, path: "/System/Library/x")
        let foreign = RunningProcess(pid: 999_999, owner: getuid() + 1, cpu: 0, memory: 0, path: "/opt/x")
        let itself = RunningProcess(pid: getpid(), owner: getuid(), cpu: 0, memory: 0, path: "/opt/x")
        for process in [system, foreign, itself] {
            #expect(throws: ProcessListError.self) { try ProcessList.stop(process, force: false) }
        }
    }

    @Test func stopsOnlyTheMatchingProgram() throws {
        let child = Process()
        child.executableURL = URL(filePath: "/bin/sleep")
        child.arguments = ["30"]
        try child.run()
        defer { child.terminate() }
        // Same number, different program: as after the number was reused.
        let stale = RunningProcess(pid: child.processIdentifier, owner: getuid(), cpu: 0, memory: 0, path: "/opt/other")
        #expect(throws: ProcessListError.self) { try ProcessList.stop(stale, force: true) }
        #expect(child.isRunning)
        try ProcessList.stop(.init(pid: child.processIdentifier, owner: getuid(), cpu: 0, memory: 0, path: "/opt/sleep"), force: false)
        child.waitUntilExit()
        #expect(child.terminationReason == .uncaughtSignal)
    }
}

struct NetworkToolTests {
    @Test func parsesSpeedTest() throws {
        let json = #"{"dl_throughput":1000000,"ul_throughput":500000,"base_rtt":12.5,"other":"x"}"#
        #expect(try SpeedResult.parse(Data(json.utf8)) == .init(download: 1_000_000, upload: 500_000, latency: 12.5))
    }

    @Test func readsOnlyTheLastTrafficBlock() {
        let text = ",bytes_in,bytes_out,\nold.1,999,999,\n,bytes_in,bytes_out,\nCode Helper.2,5,0,\nCode Helper.3,5,1,\nidle.4,0,0,\nv1.2.5,1,1,\n"
        #expect(AppTraffic.parse(text) == [
            .init(name: "Code Helper", received: 10, sent: 1), .init(name: "v1.2", received: 1, sent: 1),
        ])
    }
}

struct HealthAdviceTests {
    private func details(pressure: DetailMetrics.Pressure, swap: Int64, days: Double) -> DetailMetrics {
        .init(cores: [], memory: .init(app: 1, wired: 1, compressed: 1, cached: 2, total: 10, swapUsed: swap, pressure: pressure),
              disk: nil, battery: nil,
              uptime: days * 86_400)
    }

    @Test func healthyMacHasNoAdvice() {
        let advice = HealthAdvice.evaluate(
            disk: .init(used: 50, total: 100), details: details(pressure: .normal, swap: 1, days: 2), batteryCapacity: 95, brokenStartupItems: 0)
        #expect(advice.isEmpty)
    }

    @Test func reportsEachProblemOnce() {
        let advice = HealthAdvice.evaluate(
            disk: .init(used: 95, total: 100), details: details(pressure: .warning, swap: 9, days: 20), batteryCapacity: 70, brokenStartupItems: 2)
        #expect(advice == [.diskAlmostFull(free: 5), .memoryPressure(isCritical: false), .wornBattery(capacity: 70),
                           .brokenStartupItems(count: 2), .longUptime(days: 20)])
    }
}

struct DetailSamplerTests {
    /// The parts must add up, or the bar on screen lies.
    @Test func memoryPartsFillTheWholeMemory() throws {
        var sampler = DetailSampler()
        let memory = try #require(sampler.sample().memory)
        #expect(memory.used + memory.cached + memory.free >= memory.total)
        #expect(memory.used + memory.cached <= memory.total * 102 / 100)
    }

    @Test func efficiencyCoresMatchTheKernelCount() throws {
        var count: Int32 = 0, size = MemoryLayout<Int32>.size
        // Only Apple silicon has a second level.
        guard sysctlbyname("hw.perflevel1.logicalcpu", &count, &size, nil, 0) == 0 else { return }
        var sampler = DetailSampler()
        _ = sampler.sample()
        usleep(50_000)
        #expect(sampler.sample().cores.count(where: \.isEfficiency) == Int(count))
    }
}

struct ProcessGroupTests {
    private func process(_ pid: Int32, _ path: String, parent: Int32 = 1, memory: Int64 = 1) -> RunningProcess {
        .init(pid: pid, owner: getuid(), cpu: 1, memory: memory, path: path, parent: parent)
    }

    @Test func addsHelpersAndToolsToTheirApp() throws {
        let app = "/Applications/Editor.app/Contents/"
        let groups = ProcessGroup.build([
            process(20, app + "Frameworks/Helper.app/Contents/MacOS/Helper", memory: 5),
            process(30, app + "MacOS/Editor", memory: 10),
            process(40, "/bin/zsh", parent: 30, memory: 2),
            process(41, "/opt/node", parent: 40, memory: 3),
            process(50, "/usr/libexec/agent"), process(51, "/usr/libexec/agent"),
        ])
        let editor = try #require(groups.first { $0.name == "Editor" })
        #expect(editor.memory == 20)
        #expect(editor.count == 4)
        // Quitting must hit the app, not the older helper or the shell.
        #expect(editor.main.pid == 30)
        #expect(groups.first { $0.name == "agent" }?.count == 2)
        #expect(groups.count == 2)
    }

    @Test func survivesParentLoops() {
        #expect(ProcessGroup.build([process(2, "/a", parent: 3), process(3, "/b", parent: 2)]).count == 2)
    }

    @Test func readsMemoryColumn() {
        let text = "Processes: 2 total\nPID    MEM\n445    1007M\n12  3728K+\n9 2G-\n"
        #expect(ProcessList.parseMemory(text) == [445: 1007 << 20, 12: 3728 << 10, 9: 2 << 30])
    }
}

struct LiveProcessTests {
    @Test func memoryIncludesMoreThanResidentPages() async throws {
        let own = try #require(try await ProcessList.current().first { $0.pid == getpid() })
        #expect(own.memory > 1 << 20)
        #expect(own.parent > 0)
    }
}

struct CommandRunnerTests {
    /// Once hung forever when a program ended before the wait began.
    @Test(.timeLimit(.minutes(1))) func manyShortCommandsAllReturn() async throws {
        try await withThrowingTaskGroup(of: String.self) { group in
            for number in 0..<200 {
                group.addTask {
                    String(decoding: try await CommandRunner.run(URL(filePath: "/bin/echo"), ["\(number)"]), as: UTF8.self)
                }
            }
            var seen = Set<String>()
            for try await text in group { seen.insert(text) }
            #expect(seen.count == 200)
        }
    }

    @Test(.timeLimit(.minutes(1))) func reportsFailure() async {
        await #expect(throws: CommandError.self) { try await CommandRunner.run(URL(filePath: "/usr/bin/false"), []) }
    }
}

struct LargeFileTests {
    @Test(arguments: [
        ("/Users/a/Movies/trip.mov", true), ("/Users/a/models/x.gguf", true),
        ("/Users/a/db/base/16384/25545", false), ("/Users/a/Library/x.zip", false), ("/Users/a/.cache/x.zip", false),
        ("/Users/a/Pictures/P.photoslibrary/x.mov", false), ("/Users/b/x.zip", false),
    ])
    func picksStandaloneFiles(path: String, expected: Bool) {
        #expect(CleanScanner.isLargeFile(path, home: "/Users/a") == expected)
    }

    @Test func moleSectionNamesStayUntranslated() {
        let items = CleanScanner(home: "/Users/a").caches(from: [
            .init(section: "Browsers", path: "/Users/a/Library/Caches/B/x", size: 1),
            .init(section: "Developer tools", path: "/Users/a/Library/Caches/D/x", size: 1),
        ])
        #expect(Set(items.map(\.category)) == [.browser, .developer])
    }
}

struct TrashedItemTests {
    @Test func noticesAnEmptiedTrash() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: file)
        let item = TrashedItem(original: file, trashed: file, size: 0)
        #expect(item.isInTrash)
        try FileManager.default.removeItem(at: file)
        #expect(!item.isInTrash)
    }
}

struct DuplicateTests {
    @Test func keepsTheOldestCopy() throws {
        let folder = URL(filePath: PathGuard.canonical(FileManager.default.temporaryDirectory.path)!).appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func make(_ name: String, _ text: String, age: Double) throws -> String {
            let file = folder.appending(path: name)
            try Data(text.utf8).write(to: file)
            try FileManager.default.setAttributes([.creationDate: Date.now.addingTimeInterval(-age)], ofItemAtPath: file.path)
            return file.path
        }
        let copy = try make("a.zip", "same", age: 10), first = try make("b.zip", "same", age: 900)
        let other = try make("c.zip", "diff", age: 5), link = folder.appending(path: "d.zip").path
        try FileManager.default.linkItem(atPath: other, toPath: link)
        let result = DuplicateFinder(home: folder.path).group([copy, first, other, link])
        #expect(result.items.flatMap(\.requests).map(\.path) == [copy])
        #expect(result.kept == [first])
    }
}

struct RemovedCaskTests {
    @Test func noticesARemovedApp() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString)
        let version = root.appending(path: "cask/1.0"), app = root.appending(path: "Editor.app")
        try files.createDirectory(at: version, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        // Fonts and command-line tools have no app, so they always count.
        #expect(!UpdateChecker.isAppGone(cask: root.appending(path: "cask")))
        try files.createDirectory(at: app, withIntermediateDirectories: true)
        try files.createSymbolicLink(at: version.appending(path: "Editor.app"), withDestinationURL: app)
        #expect(!UpdateChecker.isAppGone(cask: root.appending(path: "cask")))
        try files.removeItem(at: app)
        #expect(UpdateChecker.isAppGone(cask: root.appending(path: "cask")))
    }
}

struct AppJobTests {
    @Test func findsJobsThatStartTheApp() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString), agents = root.appending(path: "LaunchAgents")
        try files.createDirectory(at: agents, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        for (name, program) in [("helper", "/Applications/Editor.app/Contents/x"), ("other", "/Applications/Editor.app2/x")] {
            let plist = try PropertyListSerialization.data(fromPropertyList: ["Label": name, "Program": program], format: .xml, options: 0)
            try plist.write(to: agents.appending(path: name + ".plist"))
        }
        let app = InstalledApp(url: URL(filePath: "/Applications/Editor.app"), name: "Editor", bundleID: "org.example.editor", version: "1",
                               build: "1", feedURL: nil, isAppStore: false, lastUsed: nil)
        let found = await AppCatalog(folders: [], library: root).leftovers(of: app, installed: [app])
        #expect(found.map { ($0.path as NSString).lastPathComponent } == ["helper.plist"])
        #expect(found.first?.isCertain == true)
    }
}
