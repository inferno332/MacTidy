// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Sensors report Celsius. The user can choose to read Fahrenheit.
public enum Temperature {
    public static let fahrenheitKey = "usesFahrenheit"
    public static var usesFahrenheit: Bool { UserDefaults.standard.bool(forKey: fahrenheitKey) }
    public static var unit: String { usesFahrenheit ? "°F" : "°C" }

    /// A whole number in the chosen unit.
    public static func degrees(_ celsius: Double, fahrenheit: Bool = usesFahrenheit) -> Int {
        Int((fahrenheit ? celsius * 9 / 5 + 32 : celsius).rounded())
    }

    public static func text(_ celsius: Double) -> String { "\(degrees(celsius)) \(unit)" }
}
