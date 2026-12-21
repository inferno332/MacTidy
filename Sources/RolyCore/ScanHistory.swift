// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// How a folder has changed since its baseline scan.
public struct ScanGrowth: Equatable, Sendable {
    /// Growth of this size or more is worth naming the folders behind it.
    public static let notable: Int64 = 1 << 30
    /// Nil when the baseline is from before dates were kept.
    public let since: Date?
    public let totalChange: Int64?
    /// Size change per path. Paths that did not change are left out.
    public let changes: [String: Int64]

    /// The folders that grew most, only when the whole folder grew by a lot.
    public func largestGrowers(_ count: Int = 3) -> [(path: String, change: Int64)] {
        guard (totalChange ?? 0) >= Self.notable else { return [] }
        return changes.filter { $0.value > 0 }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(count).map { ($0.key, $0.value) }
    }
}

/// The sizes of the most recently scanned folders at an earlier scan, to show what grew.
public struct ScanHistory: Codable, Equatable, Sendable {
    public struct Baseline: Codable, Equatable, Sendable {
        /// Nil for a baseline from before dates were kept.
        public let date: Date?
        /// Nil for a baseline from before totals were kept.
        public let total: Int64?
        public let sizes: [String: Int64]

        public func growth(total newTotal: Int64, sizes new: [String: Int64]) -> ScanGrowth {
            let changes = new.reduce(into: [String: Int64]()) { changes, item in
                if let before = sizes[item.key], before != item.value { changes[item.key] = item.value - before }
            }
            return ScanGrowth(since: date, totalChange: total.map { newTotal - $0 }, changes: changes)
        }
    }

    public static let limit = 100
    /// A rescan within a day compares with the same baseline, so pressing Scan Again does not hide a change.
    public static let baselineAge: TimeInterval = 86_400
    private var baselines: [String: Baseline] = [:]
    /// Oldest baseline first.
    private var order: [String] = []

    public init() {}

    private enum CodingKeys: CodingKey { case baselines, sizes, order }

    /// Reads all three formats this file has had: baselines with dates, then sizes with a scan order,
    /// then only the sizes by folder path. The older two have no dates, so the next scan replaces them.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if values.contains(.baselines) {
            baselines = try values.decode([String: Baseline].self, forKey: .baselines)
            order = try values.decode([String].self, forKey: .order)
        } else {
            let sizes = values.contains(.sizes)
                ? try values.decode([String: [String: Int64]].self, forKey: .sizes)
                : try decoder.singleValueContainer().decode([String: [String: Int64]].self)
            baselines = sizes.mapValues { Baseline(date: nil, total: nil, sizes: $0) }
            order = values.contains(.order) ? try values.decode([String].self, forKey: .order) : sizes.keys.sorted()
        }
        order.removeAll { baselines[$0] == nil }
        trim()
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(baselines, forKey: .baselines)
        try values.encode(order, forKey: .order)
    }

    public subscript(folder: String) -> Baseline? { baselines[folder] }

    /// Keeps the existing baseline while it is under a day old.
    public mutating func record(_ folder: String, total: Int64, sizes: [String: Int64], now: Date = .now) {
        if let date = baselines[folder]?.date, now.timeIntervalSince(date) < Self.baselineAge { return }
        baselines[folder] = Baseline(date: now, total: total, sizes: sizes)
        order.removeAll { $0 == folder }
        order.append(folder)
        trim()
    }

    private mutating func trim() {
        let extra = order.count - Self.limit
        guard extra > 0 else { return }
        order.prefix(extra).forEach { baselines[$0] = nil }
        order.removeFirst(extra)
    }
}
