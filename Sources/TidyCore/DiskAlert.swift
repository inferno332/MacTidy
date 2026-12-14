// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Decides when to say that the disk is almost full. It sends nothing itself.
public struct DiskAlert: Sendable {
    public private(set) var lastNotified: Date?
    private var lastCheck: Date?
    public init(lastNotified: Date?) { self.lastNotified = lastNotified }

    /// True at most every 30 minutes.
    public mutating func isDue(now: Date = .now) -> Bool {
        guard Self.hasPassed(30 * 60, since: lastCheck, now: now) else { return false }
        lastCheck = now
        return true
    }

    /// True when the disk is almost full and the user was not told in the last day.
    public mutating func shouldNotify(_ disk: LiveMetrics.Usage, now: Date = .now) -> Bool {
        guard HealthAdvice.isAlmostFull(disk), Self.hasPassed(86_400, since: lastNotified, now: now) else { return false }
        lastNotified = now
        return true
    }

    private static func hasPassed(_ seconds: TimeInterval, since date: Date?, now: Date) -> Bool {
        // A date in the future means the clock was set back, so it says nothing.
        guard let date, date <= now else { return true }
        return now.timeIntervalSince(date) >= seconds
    }
}
