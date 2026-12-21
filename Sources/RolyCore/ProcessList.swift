// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

public struct RunningProcess: Identifiable, Equatable, Sendable {
    public let pid: Int32
    public let owner: UInt32
    /// Percent of one core, so 100 is a fully used core. Live once `ProcessCPU` has seen the process twice;
    /// before that it is the average that `ps` reports.
    public internal(set) var cpu: Double
    /// What Activity Monitor shows: compressed and swapped memory included.
    public internal(set) var memory: Int64
    public internal(set) var path: String
    var parent: Int32 = 0
    /// Processor time used so far, in nanoseconds. Nil for processes of other users.
    var cpuTime: UInt64?
    /// Energy used so far, in nanojoules. Nil for processes of other users.
    var energy: UInt64?
    /// Live power in watts. Nil until `ProcessCPU` has seen the process twice.
    public internal(set) var power: Double?
    /// When the process started, in the kernel's clock. Tells two programs with the same number apart.
    var started: UInt64?
    public var id: Int32 { pid }
    public var name: String { (path as NSString).lastPathComponent }
    /// The outermost app that contains the program.
    public var appURL: URL? {
        path.range(of: ".app/").map { URL(filePath: path[..<$0.lowerBound] + ".app") }
    }
    /// Why the process cannot be stopped from here. Nil when it can.
    /// Stopping parts of macOS can log the user out, so they are view-only.
    public var stopRefusal: StopRefusal? {
        if owner != getuid() { return .otherUser }
        if pid == getpid() { return .thisApp }
        guard path.hasPrefix("/") else { return .unknownProgram }
        return isPartOfMacOS ? .partOfMacOS : nil
    }
    public var canStop: Bool { stopRefusal == nil }
    /// Comes with macOS and runs by itself. Apple's own apps are the user's to open and quit,
    /// and `/usr/local` holds what the user installed.
    public var isPartOfMacOS: Bool {
        guard !path.hasPrefix("/usr/local/") else { return false }
        let isSystem = ["/System/", "/usr/", "/sbin/", "/bin/", "/Library/Apple/"].contains { path.hasPrefix($0) }
        return isSystem && !(path.contains("/System/Applications/") && path.contains(".app/Contents/MacOS/"))
    }
}

public enum StopRefusal: Equatable, Sendable {
    case partOfMacOS, otherUser, thisApp, unknownProgram
}

public enum ProcessListError: LocalizedError {
    case changed, notAllowed, failed(String)
    public var errorDescription: String? {
        switch self {
        case .changed: String(localized: "This process has quit or changed.")
        case .notAllowed: String(localized: "This process is protected.")
        case let .failed(reason): reason
        }
    }
}

public enum ProcessList {
    /// macOS only tells an app the memory use of the user's own processes.
    /// Pass `systemMemory` to fill in the others.
    public static func current(systemMemory: [Int32: Int64] = [:]) async throws -> [RunningProcess] {
        let data = try await CommandRunner.run(
            URL(filePath: "/bin/ps"), ["-axo", "pid=,ppid=,uid=,pcpu=,rss=,comm="], environment: ["LC_ALL": "C"])
        return parse(String(decoding: data, as: UTF8.self)).map { process in
            var process = process
            // A program can rename itself in the list; the kernel knows its file.
            if let path = path(of: process.pid) { process.path = path }
            let usage = usage(of: process.pid)
            if let memory = usage.map({ Int64($0.ri_phys_footprint) }) ?? systemMemory[process.pid] { process.memory = memory }
            process.cpuTime = usage.map(ProcessCPU.nanoseconds)
            process.energy = usage?.ri_energy_nj
            process.started = usage?.ri_proc_start_abstime
            return process
        }
    }

    private static func path(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    /// Nil for processes of other users.
    static func usage(of pid: Int32) -> rusage_info_v6? {
        var usage = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) }
        }
        return result == 0 ? usage : nil
    }

    /// Memory of every process, system ones included. Costs most of a second
    /// of CPU time, so ask at most about once a minute.
    public static func systemMemory() async throws -> [Int32: Int64] {
        let data = try await CommandRunner.run(
            URL(filePath: "/usr/bin/top"), ["-l", "1", "-stats", "pid,mem"], environment: ["LC_ALL": "C"])
        return parseMemory(String(decoding: data, as: UTF8.self))
    }

    static func parseMemory(_ text: String) -> [Int32: Int64] {
        var found: [Int32: Int64] = [:]
        for line in text.split(separator: "\n") {
            let fields = line.split(separator: " ")
            guard fields.count == 2, let pid = Int32(fields[0]),
                  let match = fields[1].wholeMatch(of: /(\d+)([BKMG])[+-]?/), let number = Int64(match.1) else { continue }
            found[pid] = number << ["B": 0, "K": 10, "M": 20, "G": 30][match.2, default: 0]
        }
        return found
    }

    static func parse(_ text: String) -> [RunningProcess] {
        text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
            guard fields.count == 6, let pid = Int32(fields[0]), let parent = Int32(fields[1]),
                  let owner = UInt32(fields[2]),
                  let cpu = Double(fields[3]), let kilobytes = Int64(fields[4]) else { return nil }
            return .init(pid: pid, owner: owner, cpu: cpu, memory: kilobytes * 1024,
                         path: fields[5].trimmingCharacters(in: .whitespaces), parent: parent)
        }
    }

    /// True while the number still belongs to the same program.
    public static func isRunning(_ process: RunningProcess) -> Bool {
        path(of: process.pid).map { ($0 as NSString).lastPathComponent == process.name } ?? false
    }

    /// Waits until the process has ended. False when it is still there after `timeout`,
    /// as when an app asks whether to save.
    public static func waitForExit(
        _ process: RunningProcess, timeout: Duration = .seconds(5), isRunning: (RunningProcess) -> Bool = isRunning
    ) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while isRunning(process) {
            guard ContinuousClock.now < deadline, (try? await Task.sleep(for: .milliseconds(100))) != nil else { return false }
        }
        return true
    }

    /// Asks the process to quit, or ends it at once when forced.
    public static func stop(_ process: RunningProcess, force: Bool) throws {
        guard process.canStop else { throw ProcessListError.notAllowed }
        // The number may belong to another program by now.
        guard let path = path(of: process.pid), (path as NSString).lastPathComponent == process.name else { throw ProcessListError.changed }
        guard kill(process.pid, force ? SIGKILL : SIGTERM) == 0 else {
            throw ProcessListError.failed(String(cString: strerror(errno)))
        }
    }
}
