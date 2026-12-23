// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Hides what follows secret-looking arguments before a command line is shown or copied.
public enum CommandLineRedaction {
    public static let hidden = "••••"
    private static let secretWords = ["token", "password", "passwd", "key", "secret", "auth", "cookie", "credential"]

    private static func isSecret(_ name: String) -> Bool {
        let lowered = name.lowercased()
        return secretWords.contains { lowered.contains($0) }
    }

    /// Secrets inside one argument: a header such as `Authorization: Bearer …`, the password
    /// in `scheme://user:password@host`, and `token=…` anywhere in a web address.
    private static func hidingParts(_ argument: String) -> String {
        if let header = argument.firstMatch(of: /(?:^|=)([A-Za-z0-9_-]+):(?!\/\/)\s*\S/), isSecret(String(header.1)) {
            return argument[..<header.1.endIndex] + ": " + hidden
        }
        return argument
            .replacing(/(:\/\/[^\/\s:@]*:)[^\/\s]+@/) { $0.1 + hidden + "@" }
            .replacing(/([?&])([^=&\s]+)=([^&\s]+)/) { isSecret(String($0.2)) ? "\($0.1)\($0.2)=\(hidden)" : String($0.0) }
    }

    /// Covers `--key value`, `--key=value`, `KEY=value` and what `hidingParts` finds.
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
            // A plain secret name hides the whole value, so look at the parts only without one.
            let isPlain = argument.prefixMatch(of: /-*([A-Za-z0-9_.-]+)=/).map { isSecret(String($0.1)) } ?? false
            let shown = isPlain ? argument : hidingParts(argument)
            if shown != argument {
                result.append(shown)
            } else if let equals = argument.firstIndex(of: "=") {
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
