// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Folder sizes from earlier disk scans, for the most recently scanned folders.
public struct ScanHistory: Codable, Equatable, Sendable {
    public static let limit = 100
    private var sizes: [String: [String: Int64]] = [:]
    /// Oldest scan first.
    private var order: [String] = []

    public init() {}

    private enum CodingKeys: CodingKey { case sizes, order }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if values.contains(.sizes) {
            sizes = try values.decode([String: [String: Int64]].self, forKey: .sizes)
            order = try values.decode([String].self, forKey: .order)
        } else {
            // Files from before the limit hold only the sizes, by folder path.
            sizes = try decoder.singleValueContainer().decode([String: [String: Int64]].self)
            order = sizes.keys.sorted()
        }
        trim()
    }

    public subscript(folder: String) -> [String: Int64]? { sizes[folder] }

    public mutating func record(_ folder: String, sizes new: [String: Int64]) {
        sizes[folder] = new
        order.removeAll { $0 == folder }
        order.append(folder)
        trim()
    }

    private mutating func trim() {
        let extra = order.count - Self.limit
        guard extra > 0 else { return }
        order.prefix(extra).forEach { sizes[$0] = nil }
        order.removeFirst(extra)
    }
}
