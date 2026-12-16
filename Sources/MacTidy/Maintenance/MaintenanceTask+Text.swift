// SPDX-License-Identifier: GPL-3.0-or-later
import TidyCore

extension MaintenanceTask {
    var title: String {
        switch self {
        case .quickLook: String(localized: "Rebuild thumbnails and previews")
        case .dns: String(localized: "Flush the DNS cache")
        case .launchServices: String(localized: "Repair the “Open With” menu")
        case .networkDSStore: String(localized: "Stop .DS_Store files on network and USB drives")
        case .sharing: String(localized: "Repair AirDrop and Handoff")
        case .clipboard: String(localized: "Restart the clipboard")
        case .inputMenu: String(localized: "Restart the input menu")
        case .controlCenter: String(localized: "Restart Control Center")
        case .notifications: String(localized: "Restart Notification Center")
        case .finder: String(localized: "Restart Finder")
        case .dock: String(localized: "Restart the Dock")
        }
    }

    var symbol: String {
        switch self {
        case .quickLook: "eye"
        case .dns: "network"
        case .launchServices: "list.bullet.rectangle"
        case .networkDSStore: "externaldrive"
        case .sharing: "dot.radiowaves.left.and.right"
        case .clipboard: "doc.on.clipboard"
        case .inputMenu: "keyboard"
        case .controlCenter: "switch.2"
        case .notifications: "bell"
        case .finder: "macwindow"
        case .dock: "dock.rectangle"
        }
    }

    var note: String {
        switch self {
        case .quickLook: String(localized: "When previews are broken or show the wrong picture.")
        case .dns: String(localized: "When a website has moved to a new server and your Mac has not noticed. If it still loads the old one, use Copy Command and run it in Terminal. That part needs your administrator password.")
        case .launchServices: String(localized: "When the menu lists duplicate or removed apps.")
        case .networkDSStore: String(localized: "Changes a Finder setting. Takes effect after you log in again.")
        case .sharing: String(localized: "When nearby devices do not appear or files will not send.")
        case .clipboard: String(localized: "When copy and paste stop working. What you last copied is lost.")
        case .inputMenu: String(localized: "When you cannot switch input sources or the icon disappears.")
        case .controlCenter: String(localized: "When menu bar icons are stuck or missing.")
        case .notifications: String(localized: "When notifications or widgets do not appear.")
        case .finder: String(localized: "When Finder hangs. Open Finder windows will close.")
        case .dock: String(localized: "When the Dock or Mission Control is stuck.")
        }
    }
}
