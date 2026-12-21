// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit

/// A connected accessory that reports its charge.
public struct Accessory: Equatable, Sendable, Identifiable {
    public let name: String
    public let percent: Int
    public var id: String { name }

    public init(name: String, percent: Int) {
        self.name = name
        self.percent = percent
    }
}

public enum Accessories {
    public static let limit = 5

    /// Devices that are connected now and publish `BatteryPercent` in the IORegistry, such as
    /// Apple keyboards, mice and trackpads. A walk over the registry takes a few milliseconds,
    /// so it can run whenever the page opens.
    public static func read() -> [Accessory] {
        var iterator = io_iterator_t()
        guard IORegistryCreateIterator(kIOMainPortDefault, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [Accessory] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            guard let percent = property("BatteryPercent", of: entry) as? Int, (0...100).contains(percent) else { continue }
            let name = property("Product", of: entry) as? String ?? registryName(of: entry)
            if !found.contains(where: { $0.name == name }) { found.append(Accessory(name: name, percent: percent)) }
        }
        return found
    }

    /// Devices from the IORegistry win over the last `mo status`, which may be old.
    public static func merge(status: [SystemStatus.Device], registry: [Accessory]) -> [Accessory] {
        let reported = status.filter(\.connected).compactMap { device in
            device.battery?.firstMatch(of: /(\d+)%/).flatMap { Int($0.1) }.map { Accessory(name: device.name, percent: $0) }
        }
        let fresh = Set(registry.map { $0.name.lowercased() })
        return (registry + reported.filter { !fresh.contains($0.name.lowercased()) }).prefix(limit).map { $0 }
    }

    private static func property(_ key: String, of entry: io_registry_entry_t) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private static func registryName(of entry: io_registry_entry_t) -> String {
        var name = [CChar](repeating: 0, count: 128)
        IORegistryEntryGetName(entry, &name)
        return String(decoding: name.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
