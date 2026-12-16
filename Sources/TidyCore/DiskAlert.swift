// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Decides when to say that the disk is almost full: once for each time it
/// runs low. It sends nothing itself.
public struct DiskAlert: Sendable {
    /// True from the warning until the disk has recovered.
    public private(set) var hasNotified: Bool
    private var lastCheck: Date?
    public init(hasNotified: Bool) { self.hasNotified = hasNotified }

    /// True at most every 30 minutes.
    public mutating func isDue(now: Date = .now) -> Bool {
        // A date in the future means the clock was set back, so it says nothing.
        if let lastCheck, lastCheck <= now, now.timeIntervalSince(lastCheck) < 30 * 60 { return false }
        lastCheck = now
        return true
    }

    /// True when the disk has just become almost full. It stays quiet until
    /// the disk has room again, with a margin so it does not flap at the limit.
    public mutating func shouldNotify(_ disk: LiveMetrics.Usage) -> Bool {
        if hasNotified {
            if Self.hasRecovered(disk) { hasNotified = false }
            return false
        }
        guard HealthAdvice.isAlmostFull(disk) else { return false }
        hasNotified = true
        return true
    }

    private static func hasRecovered(_ disk: LiveMetrics.Usage) -> Bool {
        disk.total > 0 && Double(disk.free) / Double(disk.total) > 0.12 && disk.free > 35_000_000_000
    }
}
