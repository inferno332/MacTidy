// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Maintenance that rebuilds system caches with Apple's own tools. No task
/// deletes user files or needs an administrator password.
public enum MaintenanceTask: String, CaseIterable, Identifiable, Sendable {
    case quickLook, dns, launchServices, sharing, clipboard, inputMenu, controlCenter, notifications, finder, dock, networkDSStore
    public var id: Self { self }

    public var commands: [(tool: String, arguments: [String])] {
        switch self {
        case .quickLook: [("/usr/bin/qlmanage", ["-r"]), ("/usr/bin/qlmanage", ["-r", "cache"])]
        case .dns: [("/usr/bin/dscacheutil", ["-flushcache"])]
        case .launchServices: [(
            "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",
            ["-gc", "-R", "-f", "/Applications"])]
        case .networkDSStore: ["DSDontWriteNetworkStores", "DSDontWriteUSBStores"].map {
            ("/usr/bin/defaults", ["write", "com.apple.desktopservices", $0, "-bool", "true"])
        }
        case .sharing: [("/usr/bin/killall", ["sharingd"])]
        case .clipboard: [("/usr/bin/killall", ["pboard"])]
        case .inputMenu: [("/usr/bin/killall", ["TextInputMenuAgent"])]
        case .controlCenter: [("/usr/bin/killall", ["ControlCenter"])]
        case .notifications: [("/usr/bin/killall", ["NotificationCenter"])]
        case .finder: [("/usr/bin/killall", ["Finder"])]
        case .dock: [("/usr/bin/killall", ["Dock"])]
        }
    }

    /// The part that needs an administrator. MacTidy never runs it; the user can copy it into Terminal.
    public var adminCommand: String? { self == .dns ? "sudo killall -HUP mDNSResponder" : nil }

    public enum Result: Equatable, Sendable { case done, wasNotRunning }

    /// These interrupt what the user is doing, so they ask first.
    public var needsConfirmation: Bool { [.finder, .clipboard, .controlCenter, .dock].contains(self) }

    /// `killall` exits with 1 when the service is not running. That is not
    /// a failure: there was nothing to restart.
    public func run(using runner: (URL, [String]) async throws -> Data = { try await CommandRunner.run($0, $1) }) async throws -> Result {
        for command in commands {
            do {
                _ = try await runner(URL(filePath: command.tool), command.arguments)
            } catch CommandError.failed(_, _, let message) where command.tool.hasSuffix("/killall") && message.contains("No matching processes") {
                return .wasNotRunning
            }
        }
        return .done
    }
}
