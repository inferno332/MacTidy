// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Decides when a low accessory battery is worth a notification: once when it falls to
/// the limit, and again only after it was charged.
public struct AccessoryAlert: Sendable {
    static let low = 20, charged = 30
    private var told: Set<Accessory.ID> = []
    public init() {}

    public mutating func due(_ accessories: [Accessory]) -> [Accessory] {
        for item in accessories where item.percent > Self.charged { told.remove(item.id) }
        let new = accessories.filter { $0.percent <= Self.low && !told.contains($0.id) }
        told.formUnion(new.map(\.id))
        return new
    }
}
