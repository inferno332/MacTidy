// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// What stands beside the menu bar icon.
enum MenuBarContent: String, CaseIterable, Identifiable {
    case both, cpu, memory, icon
    static let key = "menuBarContent"
    static var current: Self { UserDefaults.standard.string(forKey: key).flatMap(Self.init) ?? .both }

    var id: Self { self }
    var showsCPU: Bool { self == .both || self == .cpu }
    var showsMemory: Bool { self == .both || self == .memory }
    var title: LocalizedStringKey {
        switch self {
        case .both: "CPU and memory"
        case .cpu: "CPU"
        case .memory: "Memory"
        case .icon: "Icon only"
        }
    }
}
