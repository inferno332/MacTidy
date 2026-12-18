// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A failed update in plain words, with what to run by hand and the raw text.
public struct UpdateFailure: LocalizedError, Equatable, Sendable {
    public let summary: String
    /// What the user can paste into Terminal.
    public let command: String?
    /// The tool's own message, for those who want it.
    public let details: String
    public var errorDescription: String? { summary }

    public init(summary: String, command: String? = nil, details: String = "") {
        self.summary = summary
        self.command = command
        self.details = details
    }

    static func brew(_ error: Error, command: String) -> UpdateFailure {
        var details = error.localizedDescription
        if case let CommandError.failed(_, _, message) = error { details = message }
        return UpdateFailure(summary: explain(details), command: command, details: details)
    }

    private static func explain(_ message: String) -> String {
        let text = message.lowercased()
        func has(_ words: String...) -> Bool { words.contains { text.contains($0) } }
        if has("sudo", "password", "terminal is required") {
            return String(localized: "This update needs an administrator password, and none was given. Update again, or run it in Terminal.")
        }
        if has("sha256", "checksum") {
            return String(localized: "The download did not match its checksum, so nothing was installed. Try again later.")
        }
        if has("brew update") {
            return String(localized: "Homebrew is out of date. Run “brew update” in Terminal, then try again.")
        }
        if has("timed out", "timeout", "curl: (28)") {
            return String(localized: "The download took too long. Check your connection and try again.")
        }
        if has("app management", "operation not permitted") {
            return String(localized: "macOS did not let MacTidy change this app. Allow MacTidy under Privacy & Security > App Management, then try again.")
        }
        return String(localized: "Homebrew could not finish this update.")
    }
}
