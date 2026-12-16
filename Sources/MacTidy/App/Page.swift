// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case status, clean, apps, disk, history, processes, startup, updates, maintenance, tools
    var id: Self { self }

    static let groups: [(title: String?, pages: [Page])] = [
        (nil, [.status]),
        (String(localized: "Free Up Space"), [.clean, .apps, .disk, .history]),
        (String(localized: "System"), [.processes, .startup, .updates, .maintenance, .tools]),
    ]

    /// Command-1 to Command-9, then Command-0.
    var shortcut: KeyEquivalent {
        let index = Page.allCases.firstIndex(of: self) ?? 0
        return KeyEquivalent(Character("\((index + 1) % 10)"))
    }

    var title: String {
        switch self {
        case .status: String(localized: "Overview")
        case .clean: String(localized: "Clean Up")
        case .apps: String(localized: "Uninstall Apps")
        case .disk: String(localized: "Disk Usage")
        case .history: String(localized: "History")
        case .processes: String(localized: "Processes")
        case .startup: String(localized: "Startup Items")
        case .updates: String(localized: "Updates")
        case .maintenance: String(localized: "Maintenance")
        case .tools: String(localized: "Tools")
        }
    }

    var symbol: String {
        switch self {
        case .status: "gauge.with.dots.needle.50percent"
        case .clean: "trash"
        case .apps: "xmark.app"
        case .disk: "internaldrive"
        case .history: "clock.arrow.circlepath"
        case .processes: "waveform.path.ecg"
        case .startup: "power"
        case .updates: "arrow.down.circle"
        case .maintenance: "wrench.and.screwdriver"
        case .tools: "square.grid.2x2"
        }
    }

    var color: Color {
        switch self {
        case .status, .processes: .softBlue
        case .clean, .updates: .softViolet
        case .apps, .tools: .softRose
        case .disk, .maintenance: .softTeal
        case .history, .startup: .softGreen
        }
    }
}
