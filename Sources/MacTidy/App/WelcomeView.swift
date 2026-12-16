// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Shown once. Explains the basics and never asks for anything by itself.
struct WelcomeView: View {
    @Environment(AccessModel.self) private var access
    @Environment(\.dismiss) private var dismiss
    @State private var hasMole = MoleCLI.isInstalled
    private let command = "brew install mole"

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text("Welcome to MacTidy").font(.title.bold())
                Text("Find what takes space on your Mac and clear it out.").foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 18) {
                WelcomeRow(symbol: "trash", color: .softRose, title: "You stay in control",
                           detail: "Scanning only looks. Files move to the Trash after you select them, and History can put them back.")
                WelcomeRow(symbol: "terminal", color: .softBlue, title: "Command-line tool",
                           detail: hasMole ? "Found. Caches and project build folders are included in Clean Up."
                           : "Not found. Without it, caches, build folders and Disk Usage are left out. To add it, run this in Terminal: \(command)") {
                    if !hasMole {
                        Button("Copy Command") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(command, forType: .string)
                        }
                        Button("Check Again") { hasMole = MoleCLI.isInstalled }
                    }
                }
                WelcomeRow(symbol: "lock.open", color: .softGreen, title: "Full Disk Access (optional)", detail: accessDetail) {
                    if access.status != .granted {
                        Link("Open System Settings", destination: FullDiskAccess.settingsURL)
                    }
                }
            }
            Button("Continue") { dismiss() }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        }
        .padding(32)
        .frame(width: 520)
    }

    private var accessDetail: LocalizedStringKey {
        switch access.status {
        case .granted: "Allowed. MacTidy can read protected folders."
        case .denied: "Not allowed. Some folders cannot be read or cleaned. You can allow it now or later in Settings."
        case .unknown: "MacTidy cannot tell. You can allow it in System Settings if some folders show as unreadable."
        }
    }
}

private struct WelcomeRow<Actions: View>: View {
    let symbol: String
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RowSymbol(name: symbol, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack { actions }.padding(.top, 2)
            }
        }
    }
}

extension WelcomeRow where Actions == EmptyView {
    init(symbol: String, color: Color, title: LocalizedStringKey, detail: LocalizedStringKey) {
        self.init(symbol: symbol, color: color, title: title, detail: detail) { EmptyView() }
    }
}
