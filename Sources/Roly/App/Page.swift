// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

enum Page: String, CaseIterable, Identifiable {
    case status, clean, apps, updates, disk, processes, startup, maintenance, tools, history
    var id: Self { self }

    static let groups: [(title: String?, pages: [Page])] = [
        (nil, [.status]),
        (String(localized: "Free Up Space"), [.clean, .apps, .updates, .disk, .history]),
        (String(localized: "System"), [.processes, .startup, .maintenance, .tools]),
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

    /// Adaptive archival accent tone calibrated for crisp legibility on both newsprint and charcoal.
    func accent(_ scheme: ColorScheme) -> Color {
        let dark = scheme == .dark
        switch self {
        case .status:
            return dark ? Color(red: 0.45, green: 0.58, blue: 0.96) : Color(red: 0.18, green: 0.31, blue: 0.78)
        case .clean:
            return .brand
        case .apps:
            return dark ? Color(red: 0.90, green: 0.55, blue: 0.25) : Color(red: 0.77, green: 0.38, blue: 0.10)
        case .disk:
            return dark ? Color(red: 0.83, green: 0.63, blue: 0.37) : Color(red: 0.62, green: 0.42, blue: 0.19)
        case .history:
            return dark ? Color(red: 0.74, green: 0.53, blue: 0.68) : Color(red: 0.48, green: 0.29, blue: 0.43)
        case .processes:
            return dark ? Color(red: 0.35, green: 0.74, blue: 0.58) : Color(red: 0.14, green: 0.48, blue: 0.35)
        case .startup:
            return dark ? Color(red: 0.52, green: 0.59, blue: 0.92) : Color(red: 0.24, green: 0.31, blue: 0.66)
        case .updates:
            return dark ? Color(red: 0.36, green: 0.70, blue: 0.83) : Color(red: 0.12, green: 0.43, blue: 0.55)
        case .maintenance:
            return dark ? Color(red: 0.52, green: 0.70, blue: 0.61) : Color(red: 0.28, green: 0.43, blue: 0.36)
        case .tools:
            return dark ? Color(red: 0.86, green: 0.45, blue: 0.50) : Color(red: 0.66, green: 0.24, blue: 0.30)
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
        Group {
            if page == .status {
                PixelBadgeView(roly: .idle)
            } else {
                PixelBadgeView(icon: page.artObject)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}
