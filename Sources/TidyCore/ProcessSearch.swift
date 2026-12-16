// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What the user typed in the process search. ":3000" asks for the program that listens on that port;
/// anything else is part of a name or path, or the start of a process number.
public struct ProcessSearch: Sendable {
    public let text: String
    private let ports: [Int32: [ProcessDetails.Port]]

    /// `ports` is only needed while `isPortSearch` is true.
    public init(_ text: String, ports: [Int32: [ProcessDetails.Port]] = [:]) {
        self.text = text.trimmingCharacters(in: .whitespaces)
        self.ports = ports
    }

    public var isEmpty: Bool { text.isEmpty }
    public var isPortSearch: Bool { text.hasPrefix(":") }

    public func matches(_ process: RunningProcess) -> Bool {
        if isPortSearch { return Int(text.dropFirst()).map { port in ports[process.pid]?.contains { $0.number == port } ?? false } ?? false }
        return process.name.localizedStandardContains(text) || process.path.localizedStandardContains(text)
            || (text.allSatisfy(\.isNumber) && String(process.pid).hasPrefix(text))
    }

    public func matches(_ group: ProcessGroup) -> Bool { isEmpty || nameMatches(group) || group.members.contains(where: matches) }

    /// A helper matches but the app does not, so the group should open to show it.
    public func opens(_ group: ProcessGroup) -> Bool {
        !isEmpty && group.count > 1 && !nameMatches(group) && group.members.contains(where: matches)
    }

    private func nameMatches(_ group: ProcessGroup) -> Bool { !isPortSearch && group.name.localizedStandardContains(text) }
}
