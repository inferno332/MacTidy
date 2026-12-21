// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation
import IOKit.pwr_mgt

/// What the system says about one process. Read when the user asks, never for the list.
public struct ProcessDetails: Equatable, Sendable {
    public struct Port: Equatable, Sendable {
        public let number: Int
        /// Listens on every network interface, not only this Mac.
        public let isPublic: Bool
    }
    public enum Warning: Equatable, Sendable { case root, zombie, stopped, publicPort, longRunning }

    public var started: Date?
    public var threads: Int?
    /// Names of the programs that started this one, nearest first.
    public var parents: [String] = []
    /// Redacted. Nil for processes of other users.
    public var command: String?
    public var ports: [Port] = []
    public var keepsAwake = false
    public var warnings: [Warning] = []

    /// Ports come from `ListeningPorts`, which reads them for every process at once.
    public mutating func setPorts(_ new: [Port]) {
        ports = new
        warnings.removeAll { $0 == .publicPort }
        if new.contains(where: \.isPublic) { warnings.append(.publicPort) }
    }

    public static func read(pid: Int32) -> ProcessDetails {
        var details = ProcessDetails()
        var info = proc_bsdinfo()
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0 else { return details }
        details.started = Date(timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec))
        var task = proc_taskinfo()
        if proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, Int32(MemoryLayout<proc_taskinfo>.size)) > 0 { details.threads = Int(task.pti_threadnum) }
        details.parents = parentNames(of: pid, parent: Int32(info.pbi_ppid))
        details.command = arguments(of: pid).map { CommandLineRedaction.redact($0).joined(separator: " ") }
        details.keepsAwake = keepsMacAwake(pid)
        details.warnings = warnings(info)
        return details
    }

    private static func warnings(_ info: proc_bsdinfo) -> [Warning] {
        var found: [Warning] = []
        if info.pbi_uid == 0 { found.append(.root) }
        if info.pbi_status == UInt32(SZOMB) { found.append(.zombie) }
        if info.pbi_status == UInt32(SSTOP) { found.append(.stopped) }
        if Date.now.timeIntervalSince1970 - TimeInterval(info.pbi_start_tvsec) > 90 * 86_400 { found.append(.longRunning) }
        return found
    }

    private static func parentNames(of pid: Int32, parent: Int32) -> [String] {
        var names: [String] = [], next = parent
        while next > 1, names.count < 8 {
            var buffer = [UInt8](repeating: 0, count: 256)
            guard proc_name(next, &buffer, UInt32(buffer.count)) > 0 else { break }
            names.append(String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self))
            var info = proc_bsdinfo()
            guard proc_pidinfo(next, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size)) > 0 else { break }
            next = Int32(info.pbi_ppid)
        }
        return names
    }

    /// The kernel only tells a process's own user. Layout: argument count, program path, then the arguments.
    static func arguments(of pid: Int32) -> [String]? {
        var mib = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return nil }
        let count = buffer.prefix(4).enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        // Empty arguments count too: skipping one would pull in the environment, which can hold secrets.
        let rest = buffer[4..<size].drop { $0 != 0 }.drop { $0 == 0 }
        return rest.split(separator: 0, maxSplits: count, omittingEmptySubsequences: false).prefix(count).map { String(decoding: $0, as: UTF8.self) }
    }

    private static func keepsMacAwake(_ pid: Int32) -> Bool {
        var assertions: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&assertions) == kIOReturnSuccess,
              let byProcess = assertions?.takeRetainedValue() as? [Int: [[String: Any]]] else { return false }
        let types: Set<String> = ["PreventUserIdleSystemSleep", "PreventSystemSleep", "PreventUserIdleDisplaySleep", "NoIdleSleepAssertion"]
        return byProcess[Int(pid)]?.contains { types.contains($0["AssertType"] as? String ?? "") } ?? false
    }
}
