// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// An app with all its helpers, or system processes that share a program.
public struct ProcessGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let appURL: URL?
    public let cpu: Double
    public let memory: Int64
    public let count: Int
    /// Quitting this one quits the group.
    public let main: RunningProcess
    /// The program that started the main process. Nil when macOS did.
    public let launcher: String?
    public let members: [RunningProcess]
    /// Watts of all members that macOS gives a number for. Nil when there is none.
    public let power: Double?

    public init(
        id: String, name: String, appURL: URL?, cpu: Double, memory: Int64, count: Int,
        main: RunningProcess, launcher: String?, members: [RunningProcess]
    ) {
        self.id = id
        self.name = name
        self.appURL = appURL
        self.cpu = cpu
        self.memory = memory
        self.count = count
        self.main = main
        self.launcher = launcher
        self.members = members
        var totalPower = 0.0
        var hasPower = false
        for member in members {
            if let watts = member.power {
                totalPower += watts
                hasPower = true
            }
        }
        self.power = hasPower ? totalPower : nil
    }

    public static func build(_ processes: [RunningProcess]) -> [ProcessGroup] {
        var byID: [Int32: (process: RunningProcess, appURL: URL?)] = [:]
        byID.reserveCapacity(processes.count)
        for process in processes where byID[process.pid] == nil {
            byID[process.pid] = (process, process.appURL)
        }
        /// The topmost app among the process and its ancestors. A tool started
        /// from an app counts as that app's use.
        func app(of process: RunningProcess, ownURL: URL?) -> URL? {
            var found = ownURL, current = process
            for _ in 0..<64 {
                guard current.parent > 1, let parent = byID[current.parent] else { break }
                if let parentURL = parent.appURL { found = parentURL }
                current = parent.process
            }
            return found
        }
        let tagged = processes.map { process -> (RunningProcess, URL?, URL?) in
            let ownURL = byID[process.pid]?.appURL
            return (process, ownURL, app(of: process, ownURL: ownURL))
        }
        let groups = Dictionary(grouping: tagged) { $0.2?.path ?? $0.0.path }
        return groups.compactMap { id, members in
            let url = members[0].2
            let own = members.compactMap { url == nil || $0.1 == url ? $0.0 : nil }
            let program = url.map { $0.path + "/Contents/MacOS/" }
            guard let main = own.min(by: {
                let first = program.map($0.path.hasPrefix) ?? true, second = program.map($1.path.hasPrefix) ?? true
                return first != second ? first : $0.pid < $1.pid
            }) else { return nil }
            let rawMembers = members.map(\.0)
            return ProcessGroup(
                id: id, name: url?.deletingPathExtension().lastPathComponent ?? main.name, appURL: url,
                cpu: rawMembers.reduce(0) { $0 + $1.cpu }, memory: rawMembers.reduce(0) { $0 + $1.memory },
                count: rawMembers.count, main: main,
                launcher: main.parent > 1 ? byID[main.parent]?.process.name : nil, members: rawMembers)
        }
    }

    /// One row per process, largest first, for showing a group opened up.
    /// Each has its own id: rows that share one would vanish from a list.
    public var memberRows: [ProcessGroup] {
        members.sorted { $0.memory > $1.memory }.map { process in
            ProcessGroup(id: "\(id)/\(process.pid)", name: process.name, appURL: process.appURL, cpu: process.cpu,
                         memory: process.memory, count: 1, main: process, launcher: nil, members: [process])
        }
    }
}
