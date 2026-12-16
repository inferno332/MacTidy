// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Something on this Mac that deserves attention, most urgent first.
public enum HealthAdvice: Equatable, Hashable, Sendable {
    case driveFailing
    case diskAlmostFull(free: Int64)
    case overheating(isCritical: Bool)
    case memoryPressure(isCritical: Bool, swapUsed: Int64)
    /// A program that has used more than one core for minutes.
    case busyProcess(name: String)
    case longUptime(days: Int)
    case wornBattery(capacity: Int)
    case manyBatteryCycles(count: Int)
    case brokenStartupItems(count: Int)
    case newStartupItems(count: Int)

    /// What Apple rates Mac laptop batteries for.
    static let ratedCycles = 1000

    /// Low means under 10% and under 30 GB: a big disk with a fifth left is fine.
    public static func isAlmostFull(_ disk: LiveMetrics.Usage) -> Bool {
        disk.total > 0 && Double(disk.free) / Double(disk.total) < 0.10 && disk.free < 30_000_000_000
    }

    public static func evaluate(
        disk: LiveMetrics.Usage?, details: DetailMetrics?, batteryCapacity: Int?, brokenStartupItems: Int, newStartupItems: Int = 0,
        busyProcess: String? = nil, heat: ProcessInfo.ThermalState = .nominal, isDriveFailing: Bool = false
    ) -> [HealthAdvice] {
        var found: [HealthAdvice] = []
        if isDriveFailing { found.append(.driveFailing) }
        if let disk, isAlmostFull(disk) { found.append(.diskAlmostFull(free: disk.free)) }
        if heat == .serious || heat == .critical { found.append(.overheating(isCritical: heat == .critical)) }
        // Swap alone says little: macOS swaps while memory is fine.
        if let memory = details?.memory, memory.pressure != .normal {
            found.append(.memoryPressure(isCritical: memory.pressure == .critical, swapUsed: memory.swapUsed))
        }
        if let busyProcess { found.append(.busyProcess(name: busyProcess)) }
        // Before the lasting conditions, which would otherwise hide it.
        if newStartupItems > 0 { found.append(.newStartupItems(count: newStartupItems)) }
        if let batteryCapacity, (1..<80).contains(batteryCapacity) {
            found.append(.wornBattery(capacity: batteryCapacity))
        } else if let cycles = details?.battery?.cycles, cycles >= ratedCycles {
            found.append(.manyBatteryCycles(count: cycles))
        }
        if brokenStartupItems > 0 { found.append(.brokenStartupItems(count: brokenStartupItems)) }
        if let uptime = details?.uptime, uptime >= 14 * 86_400 { found.append(.longUptime(days: Int(uptime / 86_400))) }
        return found
    }
}
