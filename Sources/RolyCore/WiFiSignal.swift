// SPDX-License-Identifier: GPL-3.0-or-later
import CoreWLAN
import Foundation

public enum WiFiSignal: Sendable {
    case strong, fair, weak

    /// Reading in dBm of the joined network. Nil when Wi-Fi is off or not joined.
    public static func current() -> Int? {
        let value = CWWiFiClient.shared().interface()?.rssiValue()
        // The system answers 0 when it has no reading.
        return value == 0 ? nil : value
    }

    public init(dBm: Int) {
        self = dBm >= -60 ? .strong : dBm >= -72 ? .fair : .weak
    }
}
