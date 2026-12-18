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

    /// The fill behind the sidebar symbol, as in System Settings: strong system colors,
    /// each page its own, so the sidebar can be read by color.
    /// The page's tile, in the garden's paper: warm leaf colors for the pages that
    /// free space, cool moss, water and stone for the ones that look after the system.
    var tileColor: Color {
        let (r, g, b): (Double, Double, Double) = switch self {
        case .status: (0.36, 0.50, 0.28)
        case .clean: (0.78, 0.24, 0.16)
        case .apps: (0.86, 0.46, 0.16)
        case .disk: (0.76, 0.56, 0.22)
        case .history: (0.48, 0.33, 0.24)
        case .processes: (0.16, 0.45, 0.47)
        case .startup: (0.30, 0.46, 0.30)
        case .updates: (0.22, 0.36, 0.52)
        case .maintenance: (0.42, 0.43, 0.44)
        case .tools: (0.28, 0.40, 0.40)
        }
        return Color(red: r, green: g, blue: b)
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

/// A cream symbol on a small tile of colored card, cut like the garden's paper.
struct PageIcon: View {
    let page: Page

    var body: some View {
        Image(systemName: page.symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(red: 0.99, green: 0.96, blue: 0.90))
            .frame(width: 20, height: 20)
            .background(page.tileColor, in: .rect(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.black.opacity(0.25), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.25), radius: 0.8, y: 0.8)
            .accessibilityHidden(true)
    }
}
