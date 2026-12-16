// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What the startup drive says about itself (SMART).
public enum DriveHealth {
    /// False when the drive does not report it.
    public static func isFailing() async -> Bool {
        let data = try? await CommandRunner.run(URL(filePath: "/usr/sbin/diskutil"), ["info", "-plist", "/"])
        return data.map(isFailing(report:)) ?? false
    }

    static func isFailing(report: Data) -> Bool {
        let values = try? PropertyListSerialization.propertyList(from: report, format: nil) as? [String: Any]
        return values?["SMARTStatus"] as? String == "Failing"
    }
}
