// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Time Machine snapshots kept on the startup disk. Only counts them.
public enum LocalSnapshots {
    /// Nil when macOS gives no answer.
    public static func count() async -> Int? {
        let output = try? await CommandRunner.run(URL(filePath: "/usr/bin/tmutil"), ["listlocalsnapshots", "/"])
        return output.map { parse(String(decoding: $0, as: UTF8.self)) }
    }

    /// The list also names snapshots that system updates made.
    static func parse(_ text: String) -> Int {
        text.split(whereSeparator: \.isNewline).count { $0.hasPrefix("com.apple.TimeMachine.") }
    }
}
