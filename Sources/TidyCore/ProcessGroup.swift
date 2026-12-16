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
    public var power: Double? {
        let known = members.compactMap(\.power)
        return known.isEmpty ? nil : known.reduce(0, +)
    }

    public static func build(_ processes: [RunningProcess]) -> [ProcessGroup] {
        let byID = Dictionary(processes.map { ($0.pid, $0) }) { first, _ in first }
        /// The topmost app among the process and its ancestors. A tool started
        /// from an app counts as that app's use.
        func app(of process: RunningProcess) -> URL? {
            var found = process.appURL, current = process
            for _ in 0..<64 {
                guard current.parent > 1, let parent = byID[current.parent] else { break }
                found = parent.appURL ?? found
                current = parent
            }
            return found
        }
        let groups = Dictionary(grouping: processes.map { ($0, app(of: $0)) }) { $0.1?.path ?? $0.0.path }
        return groups.compactMap { id, members in
            let url = members[0].1
            let own = members.map(\.0).filter { url == nil || $0.appURL == url }
            let program = url.map { $0.path + "/Contents/MacOS/" }
            guard let main = own.min(by: {
                let first = program.map($0.path.hasPrefix) ?? true, second = program.map($1.path.hasPrefix) ?? true
                return first != second ? first : $0.pid < $1.pid
            }) else { return nil }
            return ProcessGroup(
                id: id, name: url?.deletingPathExtension().lastPathComponent ?? main.name, appURL: url,
                cpu: members.reduce(0) { $0 + $1.0.cpu }, memory: members.reduce(0) { $0 + $1.0.memory },
                count: members.count, main: main,
                launcher: main.parent > 1 ? byID[main.parent]?.name : nil, members: members.map(\.0))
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
