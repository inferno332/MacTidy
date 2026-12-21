// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

enum Spotlight {
    /// Paths that match `query`. Empty when Spotlight does not answer or the search was cancelled.
    static func paths(_ query: String, in folder: String) async -> [String] {
        let found = try? await CommandRunner.run(URL(filePath: "/usr/bin/mdfind"), ["-0", "-onlyin", folder, query])
        return String(decoding: found ?? Data(), as: UTF8.self).split(separator: "\0").map(String.init)
    }
}
