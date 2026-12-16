// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

/// A forgotten developer tool that still holds memory.
public struct IdleHelper: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case gradleDaemon, esbuild, viteServer, headlessChrome, typeScriptWatch }
    public let process: RunningProcess
    public let kind: Kind
    public var id: Int32 { process.pid }
}

/// Finds the helpers of a closed terminal or editor. Only worth listing when memory is tight.
public enum IdleHelpers {
    public static let minimumAge: TimeInterval = 3600
    /// Percent of one core. Anything above is at work.
    static let idleCPU = 1.0

    public static func pressure() -> DetailMetrics.Pressure {
        var level: Int32 = 1, size = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0)
        return .init(rawValue: Int(level)) ?? .normal
    }

    /// Own programs from a fixed list that were started by a program that has ended, are over an hour old and do
    /// nothing. Whoever started a process is only certain to be gone when launchd (process 1) has adopted it;
    /// a process whose parent is unknown is left out.
    public static func find(in processes: [RunningProcess], pressure: DetailMetrics.Pressure) -> [IdleHelper] {
        find(in: processes, pressure: pressure, now: mach_absolute_time(), arguments: ProcessDetails.arguments)
    }

    /// `arguments` reads a process's command line, `now` is the kernel clock.
    static func find(
        in processes: [RunningProcess], pressure: DetailMetrics.Pressure, now: UInt64, arguments: (Int32) -> [String]?
    ) -> [IdleHelper] {
        guard pressure != .normal else { return [] }
        return processes.compactMap { process in
            guard process.parent == 1, process.canStop, process.cpu < idleCPU,
                  let started = process.started, seconds(from: started, to: now) >= minimumAge,
                  mayBeHelper(process.name), let arguments = arguments(process.pid),
                  let kind = kind(program: process.name, arguments: arguments) else { return nil }
            return IdleHelper(process: process, kind: kind)
        }
        .sorted { $0.process.memory > $1.process.memory }
    }

    static func mayBeHelper(_ program: String) -> Bool {
        ["java", "node", "esbuild"].contains(program) || program.localizedCaseInsensitiveContains("chrome")
    }

    static func kind(program: String, arguments: [String]) -> IdleHelper.Kind? {
        let names = Set(arguments.dropFirst().map { ($0 as NSString).lastPathComponent })
        switch program {
        case "esbuild": return .esbuild
        case "java": return arguments.contains { $0.hasSuffix("GradleDaemon") } ? .gradleDaemon : nil
        case "node":
            if !names.isDisjoint(with: ["vite", "vite.js"]) { return .viteServer }
            return names.contains("tsc") && !names.isDisjoint(with: ["--watch", "-w"]) ? .typeScriptWatch : nil
        default: return arguments.contains { $0.hasPrefix("--headless") } ? .headlessChrome : nil
        }
    }

    static func seconds(from start: UInt64, to end: UInt64) -> TimeInterval {
        var timebase = mach_timebase_info()
        mach_timebase_info(&timebase)
        guard end > start else { return 0 }
        return Double(end - start) * Double(timebase.numer) / Double(max(timebase.denom, 1)) / 1e9
    }
}
