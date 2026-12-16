// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation
import IOKit
import IOKit.ps

/// Readings for the overview page only. They cost more than the menu bar
/// values, so take them only while someone is looking.
public struct DetailMetrics: Equatable, Sendable {
    public enum Pressure: Int, Sendable { case normal = 1, warning = 2, critical = 4 }
    public struct Memory: Equatable, Sendable {
        /// `cached` is file data that macOS drops as soon as an app needs the room.
        public let app, wired, compressed, cached, total, swapUsed: Int64
        public let pressure: Pressure
        public var used: Int64 { app + wired + compressed }
        public var free: Int64 { max(total - used - cached, 0) }
    }
    public struct DiskActivity: Equatable, Sendable {
        /// Bytes per second.
        public let read, written: Double
    }
    public struct Battery: Equatable, Sendable {
        public let cycles: Int?
        /// Positive while charging, negative while the battery feeds the Mac.
        public let watts: Double?
        /// What the connected charger can deliver.
        public let chargerWatts: Int?
        /// What the whole Mac uses right now.
        public let systemWatts: Double?
        /// What comes in from the charger right now.
        public let inputWatts: Double?
        /// Until full while charging, otherwise until empty.
        public let minutesLeft: Int?
        /// Degrees Celsius.
        public let temperature: Double?
        /// Volts.
        public let voltage: Double?
        public let condition: BatteryCondition?
    }
    public struct Core: Equatable, Sendable {
        /// Percent.
        public let load: Double
        public let isEfficiency: Bool
    }
    /// Degrees Celsius. Nil when this Mac has no readable sensor.
    public var cpuTemperature: Double?
    public var gpuTemperature: Double?
    /// Revolutions per minute, one per fan.
    public var fans: [Double] = []
    /// Average number of waiting programs over 1, 5 and 15 minutes. Empty when unknown.
    public var loads: [Double] = []
    public var load: Double? { loads.first }
    /// Empty on the first sample.
    public let cores: [Core]
    public let memory: Memory?
    /// Nil on the first sample.
    public let disk: DiskActivity?
    public let battery: Battery?
    public let uptime: TimeInterval
}

public enum ChipName {
    /// "Apple M2 Pro" becomes "M2 Pro"; Intel names lose their marks and clock speed.
    public static func short(_ name: String) -> String {
        name.replacing(/\((R|TM)\)/, with: "").replacing(/\ @.*/, with: "").replacing(" CPU", with: "")
            .replacing("Apple ", with: "")
    }
}

public struct DetailSampler {
    private var previousCores: [(busy: UInt32, total: UInt32)] = []
    private var previousDisk: (read: UInt64, written: UInt64, time: ContinuousClock.Instant)?
    private let host = mach_host_self()
    private lazy var sensors = SensorReader()
    private var systemPower = RecentAverage(), inputPower = RecentAverage(), batteryPower = RecentAverage()
    private let efficiencyCores = DetailSampler.findEfficiencyCores()
    public init() {}

    public mutating func sample() -> DetailMetrics {
        var loads = [Double](repeating: 0, count: 3)
        let loadCount = max(getloadavg(&loads, 3), 0)
        return .init(cpuTemperature: sensors?.cpuTemperature, gpuTemperature: sensors?.gpuTemperature,
                     fans: sensors?.fans ?? [], loads: Array(loads.prefix(Int(loadCount))),
                     cores: cores(), memory: memory(), disk: disk(), battery: battery(), uptime: Self.uptime)
    }

    /// Only the sensor readings, and the battery for power when asked. The menu bar uses this.
    public mutating func sampleSensors(includingPower: Bool) -> DetailMetrics {
        .init(cpuTemperature: sensors?.cpuTemperature, gpuTemperature: sensors?.gpuTemperature,
              fans: sensors?.fans ?? [], cores: [], memory: nil, disk: nil,
              battery: includingPower ? battery() : nil, uptime: 0)
    }

    /// Time since boot, sleep included.
    static var uptime: TimeInterval {
        var boot = timeval(), size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return 0 }
        return Date.now.timeIntervalSince1970 - TimeInterval(boot.tv_sec)
    }

    /// Empty on Intel Macs, where all cores are alike.
    private static func findEfficiencyCores() -> Set<Int> {
        let root = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard root != 0 else { return [] }
        defer { IOObjectRelease(root) }
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(root, "IODeviceTree", &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: Set<Int> = []
        while case let cpu = IOIteratorNext(iterator), cpu != 0 {
            defer { IOObjectRelease(cpu) }
            guard let type = property(cpu, "cluster-type") as? Data, type.first == UInt8(ascii: "E") else { continue }
            if let number = property(cpu, "logical-cpu-id") as? NSNumber {
                found.insert(number.intValue)
            } else if let data = property(cpu, "logical-cpu-id") as? Data {
                found.insert(data.reversed().reduce(0) { $0 << 8 | Int($1) })
            }
        }
        return found
    }

    private mutating func cores() -> [DetailMetrics.Core] {
        var count: natural_t = 0, size: mach_msg_type_number_t = 0
        var info: processor_info_array_t?
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &info, &size) == KERN_SUCCESS, let info
        else { return [] }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(size) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        let now = (0..<Int(count)).map { core -> (busy: UInt32, total: UInt32) in
            func ticks(_ state: Int32) -> UInt32 { UInt32(bitPattern: info[core * Int(CPU_STATE_MAX) + Int(state)]) }
            let busy = ticks(CPU_STATE_USER) &+ ticks(CPU_STATE_SYSTEM) &+ ticks(CPU_STATE_NICE)
            return (busy, busy &+ ticks(CPU_STATE_IDLE))
        }
        defer { previousCores = now }
        guard previousCores.count == now.count else { return [] }
        return zip(now, previousCores).enumerated().map { index, pair in
            let total = pair.0.total &- pair.1.total
            let load = total == 0 ? 0 : min(Double(pair.0.busy &- pair.1.busy) / Double(total) * 100, 100)
            return .init(load: load, isEfficiency: efficiencyCores.contains(index))
        }
    }

    private func memory() -> DetailMetrics.Memory? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = Int64(getpagesize())
        var swap = xsw_usage(), swapSize = MemoryLayout<xsw_usage>.size
        sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0)
        var level: Int32 = 1, levelSize = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &levelSize, nil, 0)
        return .init(
            app: max(Int64(info.internal_page_count) - Int64(info.purgeable_count), 0) * page,
            wired: Int64(info.wire_count) * page, compressed: Int64(info.compressor_page_count) * page,
            cached: (Int64(info.external_page_count) + Int64(info.purgeable_count)) * page,
            total: Int64(ProcessInfo.processInfo.physicalMemory), swapUsed: Int64(swap.xsu_used),
            pressure: .init(rawValue: Int(level)) ?? .normal)
    }

    private mutating func disk() -> DetailMetrics.DiskActivity? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator)
                == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var read: UInt64 = 0, written: UInt64 = 0
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            // A mounted disk image sits on a real drive, so counting it would count twice.
            let connection = IORegistryEntrySearchCFProperty(
                service, kIOServicePlane, "Protocol Characteristics" as CFString, kCFAllocatorDefault,
                IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)) as? [String: Any]
            guard connection?["Physical Interconnect"] as? String != "Virtual Interface" else { continue }
            let statistics = Self.property(service, "Statistics") as? [String: Any]
            read &+= (statistics?["Bytes (Read)"] as? NSNumber)?.uint64Value ?? 0
            written &+= (statistics?["Bytes (Write)"] as? NSNumber)?.uint64Value ?? 0
        }
        let now = ContinuousClock.now
        defer { previousDisk = (read, written, now) }
        // Totals drop when a drive is removed; skip that sample.
        guard let last = previousDisk, read >= last.read, written >= last.written else { return nil }
        guard let elapsed = SampleGap.seconds(last.time.duration(to: now)) else { return nil }
        return .init(read: Double(read - last.read) / elapsed, written: Double(written - last.written) / elapsed)
    }

    private mutating func battery() -> DetailMetrics.Battery? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        func number(_ key: String) -> Int? { (Self.property(service, key) as? NSNumber)?.intValue }
        let reported = number("Voltage").flatMap { volts in
            number("Amperage").map { Double(volts) * Double($0) / 1_000_000 }
        }
        let charger = (Self.property(service, "AdapterDetails") as? [String: Any])?["Watts"] as? NSNumber
        let telemetry = Self.property(service, "PowerTelemetryData") as? [String: Any]
        func milliwatts(_ key: String) -> Double? {
            ((telemetry?[key] as? NSNumber)?.doubleValue).flatMap { (1...500_000).contains($0) ? $0 / 1000 : nil }
        }
        let isPluggedIn = Self.property(service, "ExternalConnected") as? Bool ?? false
        // The battery refreshes its report once a minute; the controller is live.
        let system = systemPower.add(sensors?.systemWatts) ?? milliwatts("SystemLoad")
        let input = isPluggedIn ? inputPower.add(sensors?.inputWatts) ?? milliwatts("SystemPowerIn") : inputPower.add(nil)
        let flow = batteryPower.add(BatteryPower.signed(sensors?.batteryWatts, reported: reported, isPluggedIn: isPluggedIn))
        return .init(cycles: number("CycleCount"), watts: flow,
                     chargerWatts: charger.map(\.intValue).flatMap { $0 > 0 ? $0 : nil },
                     systemWatts: system, inputWatts: input,
                     minutesLeft: Self.minutesLeft(),
                     temperature: number("Temperature").map { Double($0) / 100 }.flatMap { (0...100).contains($0) ? $0 : nil },
                     voltage: number("Voltage").map { Double($0) / 1000 }.flatMap { (3...30).contains($0) ? $0 : nil },
                     condition: Self.batteryHealth().flatMap(BatteryCondition.init(reported:)))
    }

    private static func batteryHealth() -> String? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            return details[kIOPSBatteryHealthKey] as? String
        }
        return nil
    }

    /// The same estimate macOS shows. Nil while it is still calculating.
    private static func minutesLeft() -> Int? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            let isCharging = details[kIOPSIsChargingKey] as? Bool ?? false
            let minutes = details[isCharging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int
            return minutes.flatMap { $0 > 0 ? $0 : nil }
        }
        return nil
    }

    private static func property(_ service: io_object_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }
}

/// What macOS says about the battery's service state.
public enum BatteryCondition: Equatable, Sendable {
    case normal, serviceRecommended

    public init?(reported: String) {
        switch reported.lowercased() {
        case "good": self = .normal
        case "fair", "poor", "check battery", "service battery": self = .serviceRecommended
        default: return nil
        }
    }
}
