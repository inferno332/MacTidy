// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// How long ago a file was last in use, in steps wide enough to scan a list by.
public enum FileAge: CaseIterable, Sendable {
    case week, month, halfYear, year, older, unknown

    public init(lastUsed: Date?, now: Date = .now) {
        guard let lastUsed else { self = .unknown; return }
        func isWithin(_ component: Calendar.Component, _ count: Int) -> Bool {
            Calendar.current.date(byAdding: component, value: -count, to: now).map { lastUsed >= $0 } ?? false
        }
        self = isWithin(.day, 7) ? .week : isWithin(.month, 1) ? .month : isWithin(.month, 6) ? .halfYear : isWithin(.year, 1) ? .year : .older
    }

    /// Files by age, longest unused first. The order of the files stays, and ages without files are left out.
    public static func group(
        _ files: [DiskReport.Entry], lastUsed: [String: Date], now: Date = .now
    ) -> [(age: FileAge, files: [DiskReport.Entry])] {
        let byAge = Dictionary(grouping: files) { FileAge(lastUsed: lastUsed[$0.path], now: now) }
        return [.older, .year, .halfYear, .month, .week, .unknown].compactMap { age in byAge[age].map { (age, $0) } }
    }
}
