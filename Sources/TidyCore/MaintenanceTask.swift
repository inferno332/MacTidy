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

    public func run() async throws {
        for command in commands {
            _ = try await CommandRunner.run(URL(filePath: command.tool), command.arguments)
        }
    }
}
