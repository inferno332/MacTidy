// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Whether Finder leaves `.DS_Store` files on network and USB drives. Finder reads it at login.
public struct DSStoreSetting: Sendable {
    private static let keys = ["DSDontWriteNetworkStores", "DSDontWriteUSBStores"]
    private let domain: String

    public init() { self.init(domain: "com.apple.desktopservices") }
    init(domain: String) { self.domain = domain }

    public var preventsFiles: Bool {
        CFPreferencesAppSynchronize(domain as CFString)
        return Self.keys.allSatisfy { CFPreferencesCopyAppValue($0 as CFString, domain as CFString) as? Bool == true }
    }

    /// Turning it off removes the keys, which is how macOS starts out. False when macOS did not accept the change.
    public func setPreventsFiles(_ isOn: Bool) -> Bool {
        for key in Self.keys { CFPreferencesSetAppValue(key as CFString, isOn ? kCFBooleanTrue : nil, domain as CFString) }
        return CFPreferencesAppSynchronize(domain as CFString) && preventsFiles == isOn
    }
}
