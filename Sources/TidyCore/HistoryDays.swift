// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The moves of one calendar day, newest first.
public struct HistoryDay: Identifiable, Equatable, Sendable {
    public let day: Date
    public let batches: [HistoryBatch]
    public var id: Date { day }
}

extension HistoryBatch {
    /// An empty query matches everything. Otherwise the title or an old path must contain it.
    public func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return title.localizedStandardContains(query)
            || items.contains { $0.original.path.localizedStandardContains(query) }
    }

    public static func days(of batches: [HistoryBatch], calendar: Calendar = .current) -> [HistoryDay] {
        Dictionary(grouping: batches) { calendar.startOfDay(for: $0.date) }
            .map { HistoryDay(day: $0.key, batches: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }
}
