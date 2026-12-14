// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

extension HealthAdvice {
    var title: String {
        switch self {
        case let .diskAlmostFull(free): String(localized: "Only \(bytes(free)) of disk left")
        case let .memoryPressure(isCritical): isCritical ? String(localized: "Memory overloaded") : String(localized: "Memory is tight")
        case let .heavySwap(used): String(localized: "Swap: \(memoryBytes(used))")
        case let .longUptime(days): String(localized: "On for \(days) days straight")
        case let .wornBattery(capacity): String(localized: "Battery holds \(capacity)% of its original charge")
        case let .brokenStartupItems(count): String(localized: "\(count) broken startup items")
        case let .newStartupItems(count): String(localized: "\(count) new startup items")
        }
    }

    var message: String {
        switch self {
        case .diskAlmostFull: String(localized: "macOS needs free space to run smoothly and update.")
        case .memoryPressure, .heavySwap: String(localized: "Quit apps that use a lot of memory to speed up your Mac.")
        case .longUptime: String(localized: "Restarting clears swap and stuck processes.")
        case .wornBattery: String(localized: "Consider a new battery if it runs out sooner than before.")
        case .brokenStartupItems: String(localized: "Their programs are no longer on this Mac.")
        case .newStartupItems: String(localized: "Added since you last looked. Check that you know them.")
        }
    }

    /// Where the user can act on it.
    var page: Page? {
        switch self {
        case .diskAlmostFull: .clean
        case .memoryPressure, .heavySwap: .processes
        case .brokenStartupItems, .newStartupItems: .startup
        case .longUptime, .wornBattery: nil
        }
    }
}
