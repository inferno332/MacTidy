// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Something on this Mac that deserves attention, most urgent first.
public enum HealthAdvice: Equatable, Hashable, Sendable {
    case diskAlmostFull(free: Int64)
    case memoryPressure(isCritical: Bool)
    case heavySwap(used: Int64)
    case longUptime(days: Int)
    case wornBattery(capacity: Int)
    case brokenStartupItems(count: Int)
    case newStartupItems(count: Int)

    public static func isAlmostFull(_ disk: LiveMetrics.Usage) -> Bool { disk.percent >= 90 }

    public static func evaluate(
        disk: LiveMetrics.Usage?, details: DetailMetrics?, batteryCapacity: Int?, brokenStartupItems: Int, newStartupItems: Int = 0
    ) -> [HealthAdvice] {
        var found: [HealthAdvice] = []
        if let disk, isAlmostFull(disk) { found.append(.diskAlmostFull(free: disk.total - disk.used)) }
        if let memory = details?.memory {
            if memory.pressure != .normal {
                found.append(.memoryPressure(isCritical: memory.pressure == .critical))
            } else if memory.swapUsed > memory.total / 2 {
                found.append(.heavySwap(used: memory.swapUsed))
            }
        }
        // Before the lasting conditions, which would otherwise hide it.
        if newStartupItems > 0 { found.append(.newStartupItems(count: newStartupItems)) }
        if let batteryCapacity, (1..<80).contains(batteryCapacity) { found.append(.wornBattery(capacity: batteryCapacity)) }
        if brokenStartupItems > 0 { found.append(.brokenStartupItems(count: brokenStartupItems)) }
        if let uptime = details?.uptime, uptime >= 14 * 86_400 { found.append(.longUptime(days: Int(uptime / 86_400))) }
        return found
    }
}
