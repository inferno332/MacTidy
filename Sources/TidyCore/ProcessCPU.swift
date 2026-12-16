// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

/// Turns processor time into load the way Activity Monitor does: the time a
/// process used since the last look, over the time that passed. `ps` reports
/// an average over up to a minute instead, so a program that just went quiet
/// would still look busy.
public struct ProcessCPU: Sendable {
    private var previous: [Int32: (busy: UInt64, energy: UInt64, started: UInt64)] = [:]
    private var lastTime: ContinuousClock.Instant?

    public init() {}

    /// Gives each process its live load and power. Processes it cannot measure keep the
    /// `ps` value: other users' processes, new ones, ones that replaced a
    /// program with the same number, and all of them after sleep.
    public mutating func apply(to processes: [RunningProcess], now: ContinuousClock.Instant = .now) -> [RunningProcess] {
        let seconds = lastTime.flatMap { SampleGap.seconds($0.duration(to: now)) }
        let before = previous
        previous = [:]
        lastTime = now
        return processes.map { process in
            guard let busy = process.cpuTime, let started = process.started else { return process }
            let energy = process.energy ?? 0
            previous[process.pid] = (busy, energy, started)
            guard let seconds, let old = before[process.pid], old.started == started, busy >= old.busy else { return process }
            var live = process
            live.cpu = Double(busy - old.busy) / 1e9 / seconds * 100
            // Macs without energy counters report 0 for ever.
            if energy > 0, energy >= old.energy { live.power = Double(energy - old.energy) / 1e9 / seconds }
            return live
        }
    }

    /// The kernel counts in ticks of its own clock, which is not nanoseconds on Apple silicon.
    static func nanoseconds(_ usage: rusage_info_v6) -> UInt64 {
        var timebase = mach_timebase_info()
        mach_timebase_info(&timebase)
        let ticks = usage.ri_user_time &+ usage.ri_system_time
        let (numerator, denominator) = (UInt64(timebase.numer), UInt64(max(timebase.denom, 1)))
        return ticks / denominator * numerator + ticks % denominator * numerator / denominator
    }
}
