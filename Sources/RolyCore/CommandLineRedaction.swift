// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Hides what follows secret-looking arguments before a command line is shown or copied.
public enum CommandLineRedaction {
    public static let hidden = "••••"
    private static let secretWords = ["token", "password", "passwd", "key", "secret", "auth"]

    private static func isSecret(_ name: String) -> Bool {
        let lowered = name.lowercased()
        return secretWords.contains { lowered.contains($0) }
    }

    /// Covers `--key value`, `--key=value` and `KEY=value`.
    public static func redact(_ arguments: [String]) -> [String] {
        var result: [String] = []
        var hidesNext = false
        for argument in arguments {
            if hidesNext, !argument.hasPrefix("--") {
                result.append(hidden)
                hidesNext = false
                continue
            }
            hidesNext = false
            if let equals = argument.firstIndex(of: "=") {
                let name = argument[..<equals].drop { $0 == "-" }
                result.append(isSecret(String(name)) && !name.isEmpty ? "\(argument[...equals])\(hidden)" : argument)
            } else {
                hidesNext = argument.hasPrefix("-") && isSecret(argument)
                result.append(argument)
            }
        }
        return result
    }
}
