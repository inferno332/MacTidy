// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

extension MenuBarMetric {
    var title: LocalizedStringKey {
        switch self {
        case .cpu: "CPU"
        case .gpu: "GPU"
        case .memory: "Memory"
        case .disk: "Disk"
        case .temperature: "Temperature"
        case .fan: "Fan"
        case .battery: "Battery"
        case .power: "Power"
        case .network: "Network speed"
        }
    }

    /// Short enough for the menu bar.
    var label: String {
        switch self {
        case .cpu: "CPU"
        case .gpu: "GPU"
        case .memory: String(localized: "MEM", comment: "Menu bar label for memory")
        case .disk: String(localized: "SSD", comment: "Menu bar label for disk use")
        case .temperature: String(localized: "TEMP", comment: "Menu bar label for temperature")
        case .fan: String(localized: "FAN", comment: "Menu bar label for fan speed")
        case .battery: String(localized: "BAT", comment: "Menu bar label for battery")
        case .power: String(localized: "PWR", comment: "Menu bar label for power use")
        case .network: ""
        }
    }
}
