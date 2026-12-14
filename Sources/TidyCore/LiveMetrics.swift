// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

/// Cheap in-process readings for the live meters. `mo status` costs seconds of
/// CPU time per call, so it must not be polled.
public struct LiveMetrics: Sendable {
    public struct Usage: Sendable {
        public let used: Int64
        public let total: Int64
        public var percent: Double { total > 0 ? Double(used) / Double(total) * 100 : 0 }
    }
    /// Nil on the first sample: CPU load is a difference between two samples.
    public let cpuPercent: Double?
    public let memory: Usage?
    public let disk: Usage?
}

public struct LiveSampler {
    private var previous: (busy: UInt64, total: UInt64)?
    private let host = mach_host_self()

    public init() {}

    public mutating func sample() -> LiveMetrics {
        LiveMetrics(cpuPercent: cpu(), memory: memory(), disk: disk())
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
        defer { previous = now }
        // The kernel's 32-bit tick counters wrap; skip that sample.
        guard let last = previous, now.total > last.total, now.busy >= last.busy else { return nil }
        return min(Double(now.busy - last.busy) / Double(now.total - last.total) * 100, 100)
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

    private func disk() -> LiveMetrics.Usage? {
        guard let a = try? FileManager.default.attributesOfFileSystem(forPath: "/System/Volumes/Data"),
              let total = (a[.systemSize] as? NSNumber)?.int64Value,
              let free = (a[.systemFreeSize] as? NSNumber)?.int64Value else { return nil }
        return .init(used: total - free, total: total)
    }
}
