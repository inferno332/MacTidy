// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

extension HealthAdvice {
    var title: String {
        switch self {
        case .driveFailing: String(localized: "The startup drive is failing")
        case let .diskAlmostFull(free): String(localized: "Only \(bytes(free)) of disk left")
        case let .memoryPressure(isCritical, _): isCritical ? String(localized: "Memory overloaded") : String(localized: "Memory is tight")
        case let .overheating(isCritical): isCritical ? String(localized: "Your Mac is overheating") : String(localized: "Your Mac is hot")
        case let .busyProcess(name): String(localized: "\(name) keeps the processor busy")
        case let .longUptime(days): String(localized: "On for \(days) days straight")
        case let .wornBattery(capacity): String(localized: "Battery holds \(capacity)% of its original charge")
        case let .manyBatteryCycles(count): String(localized: "Battery charged \(count) times")
        case let .brokenStartupItems(count): String(localized: "\(count) broken startup items")
        case let .newStartupItems(count): String(localized: "\(count) new startup items")
        }
    }

    var message: String {
        switch self {
        case .driveFailing: String(localized: "The drive reports a hardware fault. Back up your files now and have it checked.")
        case .diskAlmostFull: String(localized: "macOS needs free space to run smoothly and update.")
        case let .memoryPressure(_, swapUsed):
            String(localized: "Quit apps that use a lot of memory to speed up your Mac.")
                + (swapUsed > 0 ? " " + String(localized: "Swap in use: \(memoryBytes(swapUsed)).") : "")
        case .overheating: String(localized: "macOS is slowing things down to cool off. Quit heavy apps and keep the vents free.")
        case .busyProcess: String(localized: "It has used more than one full core for at least 5 minutes. If you did not expect that, quit it.")
        case .longUptime: String(localized: "Restart from the Apple menu to clear swap and stuck processes.")
        case .wornBattery: String(localized: "Consider a new battery if it runs out sooner than before.")
        case .manyBatteryCycles: String(localized: "Most Mac laptop batteries are rated for 1,000 charge cycles. It may hold less from here on.")
        case .brokenStartupItems: String(localized: "Their programs are no longer on this Mac.")
        case .newStartupItems: String(localized: "Added since you last looked. Check that you know them.")
        }
    }

    /// Where the user can act on it.
    var page: Page? {
        switch self {
        case .diskAlmostFull: .clean
        case .memoryPressure, .busyProcess, .overheating: .processes
        case .brokenStartupItems, .newStartupItems: .startup
        case .driveFailing, .longUptime, .wornBattery, .manyBatteryCycles: nil
        }
    }
}
