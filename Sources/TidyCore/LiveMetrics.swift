// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation
import IOKit
import IOKit.ps

/// Cheap in-process readings for the live meters. `mo status` costs seconds of
/// CPU time per call, so it must not be polled.
public struct LiveMetrics: Equatable, Sendable {
    public struct Network: Equatable, Sendable {
        public let bytesIn: Double
        public let bytesOut: Double
    }
    public struct Battery: Equatable, Sendable {
        public let percent: Int
        public let isCharging: Bool
        public let isPluggedIn: Bool
        public let isFull: Bool
    }
    public struct Usage: Equatable, Sendable {
        public let used: Int64
        public let total: Int64
        /// Part of the free space that macOS still has to clear, such as old snapshots.
        public var purgeable: Int64 = 0
        public var free: Int64 { total - used }
        public var percent: Double { total > 0 ? Double(used) / Double(total) * 100 : 0 }
    }
    /// Nil on the first sample: CPU load is a difference between two samples.
    public let cpuPercent: Double?
    public let memory: Usage?
    public let disk: Usage?
    public let gpuPercent: Double?
    /// Bytes per second. Nil on the first sample.
    public let network: Network?
    public let battery: Battery?
}

enum SampleGap {
    /// Seconds between two samples, or nil when no rate should be made of them.
    /// After sleep or a pause the difference covers time nobody watched, and
    /// right after another sample it is mostly noise.
    static func seconds(_ gap: Duration) -> Double? {
        let seconds = gap / .seconds(1)
        return (0.1...10).contains(seconds) ? seconds : nil
    }
}

public struct LiveSampler {
    private var previous: (busy: UInt64, total: UInt64)?
    private var lastPercent: Double?
    private var previousTraffic: (counters: [String: (UInt32, UInt32)], time: ContinuousClock.Instant)?
    private var lastDisk: (usage: LiveMetrics.Usage, time: ContinuousClock.Instant)?
    private let host = mach_host_self()

    public init() {}

    /// Only what the menu bar shows. CPU always runs: its load is a difference between samples.
    public mutating func sample(for metrics: [MenuBarMetric]) -> LiveMetrics {
        LiveMetrics(cpuPercent: cpu(), memory: metrics.contains(.memory) ? memory() : nil,
                    disk: metrics.contains(.disk) ? diskUsage() : nil,
                    gpuPercent: metrics.contains(.gpu) ? gpu() : nil,
                    network: metrics.contains(.network) ? network() : nil,
                    battery: metrics.contains(.battery) ? battery() : nil)
    }

    public mutating func sample() -> LiveMetrics {
        LiveMetrics(cpuPercent: cpu(), memory: memory(), disk: diskUsage(), gpuPercent: gpu(),
                    network: network(), battery: battery())
    }

    private mutating func cpu() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = info.cpu_ticks
        let busy = UInt64(user) + UInt64(system) + UInt64(nice)
        let now = (busy: busy, total: busy + UInt64(idle))
        // The kernel may repeat an answer it gave a moment ago.
        if let previous, previous.total == now.total { return lastPercent }
        defer { previous = now }
        // The kernel's 32-bit tick counters wrap; skip that sample.
        guard let last = previous, now.total > last.total, now.busy >= last.busy else { return nil }
        let percent = min(Double(now.busy - last.busy) / Double(now.total - last.total) * 100, 100)
        lastPercent = percent
        return percent
    }

    /// App memory + wired + compressed, as Activity Monitor counts "Memory Used".
    private func memory() -> LiveMetrics.Usage? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let pages = Int64(info.internal_page_count) - Int64(info.purgeable_count)
            + Int64(info.wire_count) + Int64(info.compressor_page_count)
        return .init(used: max(pages, 0) * Int64(getpagesize()),
                     total: Int64(ProcessInfo.processInfo.physicalMemory))
    }

    /// Free space as Finder and System Settings count it. It changes slowly and
    /// the question is not free to ask, so one answer serves for half a minute.
    public mutating func diskUsage() -> LiveMetrics.Usage? {
        if let lastDisk, lastDisk.time.duration(to: .now) < .seconds(30) { return lastDisk.usage }
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                                         .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? URL(filePath: "/").resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity, let empty = values.volumeAvailableCapacity else { return nil }
        let free = max(values.volumeAvailableCapacityForImportantUsage ?? 0, Int64(empty))
        let usage = LiveMetrics.Usage(used: Int64(total) - free, total: Int64(total), purgeable: free - Int64(empty))
        lastDisk = (usage, .now)
        return usage
    }

    /// Sums physical interfaces only: a VPN tunnel repeats the same traffic.
    private mutating func network() -> LiveMetrics.Network? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var counters: [String: (UInt32, UInt32)] = [:]
        var next = list
        while let entry = next?.pointee {
            next = entry.ifa_next
            let name = String(cString: entry.ifa_name)
            guard name.hasPrefix("en"), entry.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
                  let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self).pointee else { continue }
            counters[name] = (data.ifi_ibytes, data.ifi_obytes)
        }
        let now = ContinuousClock.now
        defer { previousTraffic = (counters, now) }
        guard let last = previousTraffic else { return nil }
        guard let elapsed = SampleGap.seconds(last.time.duration(to: now)) else { return nil }
        var received = 0.0, sent = 0.0
        for (name, current) in counters {
            guard let old = last.counters[name] else { continue }
            // Counters are 32-bit; wrapping subtraction survives one overflow.
            received += Double(current.0 &- old.0)
            sent += Double(current.1 &- old.1)
        }
        return .init(bytesIn: received / elapsed, bytesOut: sent / elapsed)
    }

    /// Nil when the graphics driver does not say, as on Intel Macs.
    public static func gpuCoreCount() -> Int? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        return (IORegistryEntryCreateCFProperty(service, "gpu-core-count" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? NSNumber)?.intValue
    }

    private func gpu() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator)
                == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var highest: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            let statistics = IORegistryEntryCreateCFProperty(
                service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any]
            if let value = (statistics?["Device Utilization %"] as? NSNumber)?.doubleValue {
                highest = max(highest ?? 0, value)
            }
        }
        return highest
    }

    private func battery() -> LiveMetrics.Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let capacity = details[kIOPSCurrentCapacityKey] as? Int else { continue }
            return .init(percent: capacity, isCharging: details[kIOPSIsChargingKey] as? Bool ?? false,
                         isPluggedIn: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                         isFull: details[kIOPSIsChargedKey] as? Bool ?? false)
        }
        return nil
    }
}
