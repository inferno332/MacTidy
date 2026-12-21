// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What launchd says about a job right now.
public struct StartupRuntime: Equatable, Sendable {
    public let isLoaded: Bool
    public let pid: Int?
    public let lastExitCode: Int?

    public var isRunning: Bool { pid != nil }
    /// A job that stopped by itself with a code other than 0. One that is
    /// running again after a restart is fine.
    public var failureCode: Int? {
        guard isLoaded, !isRunning, let lastExitCode, lastExitCode != 0 else { return nil }
        return lastExitCode
    }

    public static let notLoaded = StartupRuntime(isLoaded: false, pid: nil, lastExitCode: nil)

    /// Reads the output of `launchctl print <domain>/<label>`.
    static func parse(_ text: String) -> StartupRuntime {
        func number(_ pattern: Regex<(Substring, Substring)>) -> Int? {
            text.firstMatch(of: pattern).flatMap { Int($0.1) }
        }
        return StartupRuntime(
            isLoaded: true, pid: number(/\n\s*pid = (\d+)/), lastExitCode: number(/\n\s*last exit code = (-?\d+)/))
    }
}
