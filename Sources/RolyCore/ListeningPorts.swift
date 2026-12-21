// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Which processes accept connections, and on which ports. Costs a moment, so read it
/// only when someone opens a detail or searches for a port.
public enum ListeningPorts {
    public static func read() async -> [Int32: [ProcessDetails.Port]] {
        // lsof exits with an error when nothing listens, which is not a failure here.
        let data = try? await CommandRunner.run(URL(filePath: "/usr/sbin/lsof"), ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcnL"])
        return parse(String(decoding: data ?? Data(), as: UTF8.self))
    }

    /// Reads `lsof -F` output: a `p` line starts a process, each `n` line is one address.
    static func parse(_ text: String) -> [Int32: [ProcessDetails.Port]] {
        var found: [Int32: [Int: Bool]] = [:]
        var pid: Int32?
        for line in text.split(separator: "\n") {
            guard let field = line.first else { continue }
            let value = line.dropFirst()
            if field == "p" {
                pid = Int32(value)
            } else if field == "n", let pid, let colon = value.lastIndex(of: ":"), let number = Int(value[value.index(after: colon)...]) {
                let host = value[..<colon]
                // The same port on IPv4 and IPv6 is one port; it is open if either is.
                found[pid, default: [:]][number] = (found[pid]?[number] ?? false) || !isThisMacOnly(host)
            }
        }
        return found.mapValues { $0.map { .init(number: $0.key, isPublic: $0.value) }.sorted { $0.number < $1.number } }
    }

    private static func isThisMacOnly(_ host: Substring) -> Bool {
        host == "127.0.0.1" || host == "[::1]" || host == "localhost"
    }
}
