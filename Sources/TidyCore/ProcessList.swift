// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

public struct RunningProcess: Identifiable, Equatable, Sendable {
    public let pid: Int32
    public let owner: UInt32
    public let cpu: Double
    /// What Activity Monitor shows: compressed and swapped memory included.
    public internal(set) var memory: Int64
    public internal(set) var path: String
    var parent: Int32 = 0
    public var id: Int32 { pid }
    public var name: String { (path as NSString).lastPathComponent }
    /// The outermost app that contains the program.
    public var appURL: URL? {
        path.range(of: ".app/").map { URL(filePath: path[..<$0.lowerBound] + ".app") }
    }
    /// Stopping parts of macOS can log the user out, so they are view-only.
    public var canStop: Bool {
        let isSystem = ["/System/", "/usr/", "/sbin/", "/bin/", "/Library/Apple/"].contains { path.hasPrefix($0) }
        return owner == getuid() && pid != getpid() && path.hasPrefix("/") && !isSystem
    }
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
            if let memory = footprint(process.pid) ?? systemMemory[process.pid] { process.memory = memory }
            return process
        }
    }

    private static func path(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }

    private static func footprint(_ pid: Int32) -> Int64? {
        var usage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? Int64(usage.ri_phys_footprint) : nil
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
