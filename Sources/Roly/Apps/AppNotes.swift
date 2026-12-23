// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Things to know about the selected app before it moves.
struct AppNotes: View {
    let app: InstalledApp
    let blocker: AppBlocker?
    let isRunning: Bool

    var body: some View {
        if app.isElsewhere {
            Label("Kept in \((app.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath), not in an Applications folder.",
                  systemImage: "folder")
        }
        if isRunning {
            Label("The app is open. It is asked to quit before it moves.", systemImage: "play.circle.fill")
        }
        if let blocker {
            HStack {
                Label(blocker.advice, systemImage: "lock.fill")
                Spacer()
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([app.url]) }
                    .ledgerButton()
            }
        }
        if app.traits.contains(.systemExtension) {
            Label("This app includes a system extension. It may stay in System Settings after the app is gone.",
                  systemImage: "puzzlepiece.extension")
        }
        if app.traits.contains(.developerTools) {
            Label("Commands in Terminal such as git and swift run from this app, even while it is closed.",
                  systemImage: "terminal")
        }
        if app.traits.contains(.inputMethod) {
            Label("This app is a keyboard input method. If you use it, switch to another input source first.",
                  systemImage: "keyboard")
        }
    }
}

extension AppBlocker {
    var advice: String {
        switch self {
        case .rootOwned: String(localized: "The system owns this app, so moving it may fail. Finder can ask for your password.")
        case .locked: String(localized: "This app is locked. Unlock it in Finder with Get Info, then try again.")
        case .notWritable: String(localized: "The folder holding this app is read-only, so moving it may fail. Finder can ask for your password.")
        }
    }
}

extension DataCaution {
    var reason: String {
        switch self {
        case .browser: String(localized: "Browser data: passwords, bookmarks and history.")
        case .passwordManager: String(localized: "Password manager data. It may be your only copy.")
        case .virtualMachine: String(localized: "Virtual machine data. The disks of your machines may be here.")
        case .large: String(localized: "Over 1 GB. Make sure you do not need it.")
        }
    }
}

extension LeftoverSearch.Skipped {
    var explanation: String {
        switch self {
        case .appleApp: String(localized: "Roly does not look for data of Apple apps, so none is listed.")
        case .noIdentifier: String(localized: "This app has no usable identifier, so its data cannot be matched.")
        }
    }
}
