// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

public struct SpeedResult: Equatable, Sendable, Codable {
    /// Bits per second.
    public let download, upload: Double
    /// Round trip with nothing else going on, in milliseconds.
    public let latency: Double?
    /// Round trips per minute while the line is busy.
    public let responsiveness: Double?

    public init(download: Double, upload: Double, latency: Double? = nil, responsiveness: Double? = nil) {
        self.download = download
        self.upload = upload
        self.latency = latency
        self.responsiveness = responsiveness
    }

    public enum Level: Equatable, Sendable { case low, medium, high }

    /// Calls and video stay smooth when this is high. The limits are ours: Apple does not publish them.
    public var level: Level? {
        responsiveness.map { $0 < 200 ? .low : $0 < 1000 ? .medium : .high }
    }

    /// Runs Apple's own test against Apple's servers. Takes about 15 seconds.
    /// Ending the task stops the test.
    public static func measure() async throws -> SpeedResult {
        try parse(await CommandRunner.run(URL(filePath: "/usr/bin/networkQuality"), ["-c"]))
    }

    static func parse(_ data: Data) throws -> SpeedResult {
        struct Output: Decodable {
            let dl_throughput: Double
            let ul_throughput: Double
            let base_rtt: Double?
            let responsiveness: Double?
        }
        let output = try JSONDecoder().decode(Output.self, from: data)
        return .init(download: output.dl_throughput, upload: output.ul_throughput, latency: output.base_rtt,
                     responsiveness: output.responsiveness)
    }
}

/// The last speed test, kept so the card has something to show after a restart.
public struct SpeedRecord: Equatable, Sendable, Codable {
    public let result: SpeedResult
    public let date: Date
    /// How the Mac was connected, such as "Wi-Fi".
    public let network: String?

    public init(result: SpeedResult, date: Date = .now, network: String?) {
        self.result = result
        self.date = date
        self.network = network
    }
}

/// What one process sent and received during the measured second.
public struct ProcessTraffic: Equatable, Sendable {
    public let pid: Int32
    public let received, sent: Int64

    static func parse(_ text: String) -> [ProcessTraffic] {
        let lines = text.split(separator: "\n")
        // The first block holds totals since each process started.
        guard let header = lines.lastIndex(where: { $0.contains("bytes_in") }) else { return [] }
        return lines[(header + 1)...].compactMap { line in
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            // The name ends in the process number: "Code Helper.123".
            guard fields.count >= 3, let received = Int64(fields[1]), let sent = Int64(fields[2]), received + sent > 0,
                  let dot = fields[0].lastIndex(of: "."), let pid = Int32(fields[0][fields[0].index(after: dot)...]) else { return nil }
            return ProcessTraffic(pid: pid, received: received, sent: sent)
        }
    }
}

/// One app with all its helpers.
public struct AppTraffic: Identifiable, Equatable, Sendable {
    public let group: ProcessGroup
    /// Bytes during the measured second.
    public let received, sent: Int64
    public var id: String { group.id }

    /// Measures one second. Costs about a second of CPU time, so never poll it.
    public static func measure(groups: [ProcessGroup]) async throws -> [AppTraffic] {
        let data = try await CommandRunner.run(
            URL(filePath: "/usr/bin/nettop"), ["-P", "-d", "-x", "-n", "-L", "2", "-s", "1", "-J", "bytes_in,bytes_out"])
        return byApp(ProcessTraffic.parse(String(decoding: data, as: UTF8.self)), groups: groups)
    }

    /// Busiest first. A process that is in no group has ended since, and is left out.
    static func byApp(_ traffic: [ProcessTraffic], groups: [ProcessGroup]) -> [AppTraffic] {
        var groupOf: [Int32: ProcessGroup] = [:]
        for group in groups { for member in group.members { groupOf[member.pid] = group } }
        var totals: [String: (group: ProcessGroup, received: Int64, sent: Int64)] = [:]
        for item in traffic {
            guard let group = groupOf[item.pid] else { continue }
            let old = totals[group.id] ?? (group, 0, 0)
            totals[group.id] = (group, old.received + item.received, old.sent + item.sent)
        }
        return totals.values.map { .init(group: $0.group, received: $0.received, sent: $0.sent) }
            .sorted { ($0.received + $0.sent, $1.group.name) > ($1.received + $1.sent, $0.group.name) }
    }
}

public struct NetworkAddress: Identifiable, Equatable, Sendable {
    public let interface, address: String
    public var id: String { interface + address }
    public var isTunnel: Bool { interface.hasPrefix("utun") || interface.hasPrefix("ppp") || interface.hasPrefix("ipsec") }

    /// This Mac's IPv4 addresses.
    public static func current() -> [NetworkAddress] {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return [] }
        defer { freeifaddrs(list) }
        var found: [NetworkAddress] = [], next = list
        while let entry = next?.pointee {
            next = entry.ifa_next
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_INET),
                  Int32(entry.ifa_flags) & (IFF_LOOPBACK | IFF_UP) == IFF_UP else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0
            else { continue }
            let text = String(decoding: host.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
            found.append(.init(interface: String(cString: entry.ifa_name), address: text))
        }
        return found
    }
}
