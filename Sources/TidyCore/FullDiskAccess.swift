// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Whether macOS lets MacTidy read protected folders. Opens a file that only
/// apps with Full Disk Access may read, and closes it at once. Never reads it.
public struct FullDiskAccess: Sendable {
    public enum Status: Sendable { case granted, denied, unknown }

    public static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

    private let probes: [URL]

    /// The first file that exists decides. Newer systems no longer keep one in the home folder.
    public init(probes: [URL] = [URL.homeDirectory, URL(filePath: "/")].map { $0.appending(path: "Library/Application Support/com.apple.TCC/TCC.db") }) {
        self.probes = probes
    }

    public func status() -> Status {
        probes.lazy.map(Self.status(of:)).first { $0 != .unknown } ?? .unknown
    }

    private static func status(of probe: URL) -> Status {
        let descriptor = open(probe.path, O_RDONLY)
        if descriptor >= 0 {
            close(descriptor)
            return .granted
        }
        return errno == EPERM || errno == EACCES ? .denied : .unknown
    }
}
