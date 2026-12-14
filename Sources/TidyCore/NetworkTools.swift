// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin
import Foundation

public struct SpeedResult: Equatable, Sendable {
    /// Bits per second.
    public let download, upload: Double
    public let latency: Double?

    /// Runs Apple's own test against Apple's servers. Takes about 15 seconds.
    public static func measure() async throws -> SpeedResult {
        try parse(await CommandRunner.run(URL(filePath: "/usr/bin/networkQuality"), ["-c"]))
    }

    static func parse(_ data: Data) throws -> SpeedResult {
        struct Output: Decodable {
            let dl_throughput: Double
            let ul_throughput: Double
            let base_rtt: Double?
        }
        let output = try JSONDecoder().decode(Output.self, from: data)
        return .init(download: output.dl_throughput, upload: output.ul_throughput, latency: output.base_rtt)
    }
}

public struct AppTraffic: Identifiable, Equatable, Sendable {
    public let name: String
    /// Bytes during the measured second.
    public let received, sent: Int64
    public var id: String { name }

    /// Measures one second. Costs about a second of CPU time, so never poll it.
    public static func measure() async throws -> [AppTraffic] {
        let data = try await CommandRunner.run(
            URL(filePath: "/usr/bin/nettop"), ["-P", "-d", "-x", "-n", "-L", "2", "-s", "1", "-J", "bytes_in,bytes_out"])
        return parse(String(decoding: data, as: UTF8.self))
    }

    static func parse(_ text: String) -> [AppTraffic] {
        let lines = text.split(separator: "\n")
        // The first block holds totals since each process started.
        guard let header = lines.lastIndex(where: { $0.contains("bytes_in") }) else { return [] }
        var totals: [String: (Int64, Int64)] = [:]
        for line in lines[(header + 1)...] {
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            guard fields.count >= 3, let received = Int64(fields[1]), let sent = Int64(fields[2]), received + sent > 0,
                  let dot = fields[0].lastIndex(of: ".") else { continue }
            let old = totals[String(fields[0][..<dot])] ?? (0, 0)
            totals[String(fields[0][..<dot])] = (old.0 + received, old.1 + sent)
        }
        return totals.map { .init(name: $0.key, received: $0.value.0, sent: $0.value.1) }
            .sorted { ($0.received + $0.sent, $1.name) > ($1.received + $1.sent, $0.name) }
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
