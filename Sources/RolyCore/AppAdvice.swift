// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Why data should not be ticked without a look.
public enum DataCaution: Equatable, Sendable { case browser, passwordManager, virtualMachine, large }

extension InstalledApp {
    private static let passwordManagers = ["1password", "agilebits", "bitwarden", "keepassxc", "lastpass", "dashlane", "enpass", "nordpass", "proton.pass"]
    private static let virtualMachines = ["com.parallels", "com.vmware", "org.virtualbox", "com.utmapp", "com.docker", "com.orbstack", "org.qemu"]

    /// Over this much, data is large enough to look at before it moves.
    public static let largeData: Int64 = 1_000_000_000

    public func caution(forDataOfSize size: Int64) -> DataCaution? {
        let id = bundleID.lowercased()
        if traits.contains(.browser) { return .browser }
        if Self.passwordManagers.contains(where: id.contains) { return .passwordManager }
        if Self.virtualMachines.contains(where: id.hasPrefix) { return .virtualMachine }
        return size > Self.largeData ? .large : nil
    }
}
