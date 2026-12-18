// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A small program that `sudo` runs when Homebrew needs an administrator.
/// It shows the macOS password dialog and hands what was typed straight to
/// `sudo`, so MacTidy never sees the password. Homebrew passes `SUDO_ASKPASS`
/// on and adds `sudo -A` when it is set.
enum AdminPasswordPrompt {
    /// Written once per launch, in this user's private temporary folder.
    static let helper: URL? = try? write(
        script(message: String(localized: "MacTidy needs your administrator password to update an app.")))

    static func script(message: String) -> String {
        let lines = [
            "on run argv",
            "activate",
            "return text returned of (display dialog (item 1 of argv) default answer \"\" with hidden answer with title \"MacTidy\" with icon caution)",
            "end run",
        ]
        // The message travels as an argument, so no quote in it can change the script.
        let arguments = lines.flatMap { ["-e", $0] } + [message]
        return "#!/bin/sh\nexec /usr/bin/osascript " + arguments.map(shellQuoted).joined(separator: " ") + "\n"
    }

    static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func write(_ script: String, in parent: URL = FileManager.default.temporaryDirectory) throws -> URL {
        let files = FileManager.default
        let folder = parent.appending(path: "MacTidy-askpass-\(UUID().uuidString)")
        try files.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let file = folder.appending(path: "askpass")
        guard files.createFile(atPath: file.path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o700]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return file
    }
}
