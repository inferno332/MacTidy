// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit

/// Reads temperatures and fan speeds from the system controller. Read only:
/// nothing here can change a fan or a limit.
final class SensorReader {
    private let connection: io_connect_t
    private var cpuKeys: [UInt32] = []
    private var gpuKeys: [UInt32] = []
    private var fanKeys: [UInt32] = []

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var opened: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &opened) == KERN_SUCCESS else { return nil }
        connection = opened
        findKeys()
    }

    deinit { IOServiceClose(connection) }

    /// Averages in degrees Celsius.
    var cpuTemperature: Double? { average(cpuKeys) }
    var gpuTemperature: Double? { average(gpuKeys) }
    /// Revolutions per minute. Empty on Macs without a fan.
    var fans: [Double] { fanKeys.compactMap(float) }
    /// What the whole Mac uses, in watts. The battery's own report is a minute old.
    var systemWatts: Double? { watts("PSTR") }
    /// What comes in from the charger, in watts.
    var inputWatts: Double? { watts("PDTR") }
    /// Power through the battery, in watts and without direction.
    var batteryWatts: Double? {
        guard let volts = float(Self.code("B0AV")), let amps = float(Self.code("B0AC")) else { return nil }
        return abs(volts * amps) / 1_000_000
    }

    private func watts(_ key: String) -> Double? { float(Self.code(key)).flatMap { (0...500).contains($0) ? $0 : nil } }

    /// Sensor names differ between chips, so list what this Mac has.
    private func findKeys() {
        guard let count = bytes(Self.code("#KEY"), size: 4)?.reduce(0, { $0 << 8 | Int($1) }), count < 20_000 else { return }
        for index in 0..<count {
            guard let reply = call(command: 8, index: UInt32(index)) else { continue }
            let key = reply.load(at: 0)
            switch SensorKey.kind(of: Self.text(key)) {
            case .cpu: if isPlausible(key) { cpuKeys.append(key) }
            case .gpu: if isPlausible(key) { gpuKeys.append(key) }
            case nil: break
            }
        }
        for fan in 0..<4 where float(Self.code("F\(fan)Ac")) != nil { fanKeys.append(Self.code("F\(fan)Ac")) }
    }

    private func isPlausible(_ key: UInt32) -> Bool { float(key).map { (10...120).contains($0) } ?? false }

    private func average(_ keys: [UInt32]) -> Double? {
        let values = keys.compactMap(float).filter { (10...120).contains($0) }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    private func float(_ key: UInt32) -> Double? {
        guard let info = call(key: key, command: 9), case let size = Int(info.load(at: 28)), (1...32).contains(size),
              let data = bytes(key, size: size) else { return nil }
        return SensorKey.value(data, type: Self.text(info.load(at: 32)))
    }

    private func bytes(_ key: UInt32, size: Int) -> [UInt8]? {
        call(key: key, command: 5, size: UInt32(size)).map { Array($0.raw[48..<48 + size]) }
    }

    /// The controller's 80 byte message. Offsets follow its C struct.
    private struct Message {
        var raw = [UInt8](repeating: 0, count: 80)
        func load(at offset: Int) -> UInt32 { raw.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) } }
        mutating func store(_ value: UInt32, at offset: Int) {
            raw.withUnsafeMutableBytes { $0.storeBytes(of: value, toByteOffset: offset, as: UInt32.self) }
        }
    }

    private func call(key: UInt32 = 0, command: UInt8, size: UInt32 = 0, index: UInt32 = 0) -> Message? {
        var input = Message(), output = Message(), length = 80
        input.store(key, at: 0)
        input.store(size, at: 28)
        input.raw[42] = command
        input.store(index, at: 44)
        let result = IOConnectCallStructMethod(connection, 2, input.raw, 80, &output.raw, &length)
        return result == KERN_SUCCESS && output.raw[40] == 0 ? output : nil
    }

    private static func text(_ code: UInt32) -> String {
        String(decoding: [24, 16, 8, 0].map { UInt8(code >> $0 & 255) }, as: UTF8.self)
    }

    private static func code(_ text: String) -> UInt32 { text.utf8.reduce(0) { $0 << 8 | UInt32($1) } }
}

/// What the controller's keys and number formats mean.
enum SensorKey {
    enum Kind { case cpu, gpu }
    #if arch(x86_64)
    static let isIntel = true
    #else
    static let isIntel = false
    #endif

    /// The same letters mean other things on Intel: "Tp" is the power supply there.
    static func kind(of key: String, isIntel: Bool = isIntel) -> Kind? {
        if isIntel {
            // Dies and cores only; the sensors beside the chip read much lower.
            if key.wholeMatch(of: /TC\d[CcDEF]/) != nil { return .cpu }
            return key == "TCGC" || key.wholeMatch(of: /TG\dD/) != nil ? .gpu : nil
        }
        return key.hasPrefix("Tp") || key.hasPrefix("Te") ? .cpu : key.hasPrefix("Tg") ? .gpu : nil
    }

    /// Apple chips and late Intel Macs send floats, older Intel Macs fixed point numbers.
    static func value(_ bytes: [UInt8], type: String, isIntel: Bool = isIntel) -> Double? {
        switch (type, bytes.count) {
        case ("flt ", 4):
            let value = Double(Float(bitPattern: bytes.reversed().reduce(0) { $0 << 8 | UInt32($1) }))
            return value.isFinite ? value : nil
        case ("sp78", 2): return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256
        case ("fpe2", 2): return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1])) / 4
        case ("ui16", 2), ("si16", 2):
            // Apple chips put the low byte first.
            let word = isIntel ? UInt16(bytes[0]) << 8 | UInt16(bytes[1]) : UInt16(bytes[1]) << 8 | UInt16(bytes[0])
            return type == "ui16" ? Double(word) : Double(Int16(bitPattern: word))
        default: return nil
        }
    }
}

/// The mean of the last seconds. Power jumps several times a second, so a single reading says little.
struct RecentAverage {
    var window: TimeInterval = 10
    private var readings: [(time: TimeInterval, value: Double)] = []

    init(window: TimeInterval = 10) { self.window = window }

    /// Nil clears the past, such as after unplugging.
    mutating func add(_ value: Double?, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Double? {
        guard let value else { readings = []; return nil }
        readings.removeAll { time - $0.time > window }
        readings.append((time, value))
        return readings.reduce(0) { $0 + $1.value } / Double(readings.count)
    }
}

/// The highest reading of the last minutes.
public struct RecentPeak: Sendable {
    private let window: TimeInterval
    private var readings: [(time: TimeInterval, value: Double)] = []

    public init(window: TimeInterval = 300) { self.window = window }

    public mutating func add(_ value: Double, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Double {
        readings.removeAll { time - $0.time > window }
        readings.append((time, value))
        return readings.lazy.map(\.value).max() ?? value
    }
}

enum BatteryPower {
    /// Positive while charging. `reported` can be a minute old, so the cable decides first.
    static func signed(_ live: Double?, reported: Double?, isPluggedIn: Bool) -> Double? {
        guard let live else { return reported }
        return isPluggedIn && (reported ?? 0) >= 0 ? live : -live
    }
}
