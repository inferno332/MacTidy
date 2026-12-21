// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Why moving an app to the Trash is likely to fail, found before the user tries.
public enum AppBlocker: Equatable, Sendable {
    case rootOwned, locked, notWritable

    public static func check(_ app: URL) -> AppBlocker? {
        var info = stat()
        guard lstat(app.path, &info) == 0 else { return nil }
        if info.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE) != 0 { return .locked }
        guard access(app.deletingLastPathComponent().path, W_OK) != 0 else { return nil }
        return info.st_uid == 0 ? .rootOwned : .notWritable
    }
}
