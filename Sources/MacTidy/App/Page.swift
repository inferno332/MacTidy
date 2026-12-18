// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt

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

    /// The page's tile in the sidebar, from the illustration palette: warm for the pages that
    /// free space, cool for the ones that look after the system.
    var tileColor: Color {
        let hex: UInt32 = switch self {
        case .status: 0x3152DA
        case .clean: 0xE0533A
        case .apps: 0xD6701E
        case .disk: 0xB0814A
        case .history: 0x9C6B48
        case .processes: 0x3F9A75
        case .startup: 0x253063
        case .updates: 0x223AA6
        case .maintenance: 0x7C829C
        case .tools: 0x3A4064
        }
        return Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// The object that stands for the page in its start and empty states.
    var artObject: ArtObject {
        switch self {
        case .status, .clean: .dustBall
        case .apps: .box
        case .disk: .drawer
        case .history: .ledger
        case .processes: .windUpKey
        case .startup: .alarmClock
        case .updates: .parcel
        case .maintenance: .oilCan
        case .tools: .toolbox
        }
    }

    /// What Roly is doing beside the page's object before the page has anything to show.
    var startPose: RolyPose {
        switch self {
        case .history, .startup: .resting
        default: .idle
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

/// A cream symbol on a small inked tile, drawn in the illustrations' line: an ink edge and a hard shadow.
struct PageIcon: View {
    let page: Page

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5.5, style: .continuous)
        Image(systemName: page.symbol)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(Ink.card)
            .frame(width: 20, height: 20)
            .background(page.tileColor, in: shape)
            .overlay(shape.strokeBorder(Ink.ink, lineWidth: 1.2))
            .background(shape.fill(Ink.ink.opacity(0.85)).offset(x: 1, y: 1.3))
            .accessibilityHidden(true)
    }
}
