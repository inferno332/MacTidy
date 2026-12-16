// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The rules of Keep Awake that do not depend on the system.
public enum AwakePolicy {
    /// On battery at or below this, the Mac is let go so it does not run flat.
    public static let lowBatteryPercent = 20

    public static func shouldPause(percent: Int, onBattery: Bool) -> Bool {
        onBattery && percent <= lowBatteryPercent
    }

    /// The next moment the clock shows this time, today or tomorrow.
    public static func next(hour: Int, minute: Int, after now: Date, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute), matchingPolicy: .nextTime)
    }

    /// What survives a relaunch: when it should end, or nil for no end.
    public struct Session: Codable, Equatable, Sendable {
        public let deadline: Date?
        public init(deadline: Date?) { self.deadline = deadline }
        public func isActive(at now: Date) -> Bool { deadline.map { $0 > now } ?? true }
    }
}
