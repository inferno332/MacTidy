// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

/// Shown once. Explains the basics and never asks for anything by itself.
struct WelcomeView: View {
    @Environment(AccessModel.self) private var access
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var hasMole = MoleCLI.isInstalled
    private let command = "brew install mole"

    var body: some View {
        VStack(spacing: 0) {
            MenuBarCompanionHeader(pose: .idle) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome to Roly")
                        .font(.system(size: 22, weight: .heavy))
                        .tracking(-0.4)
                        .foregroundStyle(Surface.ink(scheme))
                    Text("Find what takes space on your Mac and clear it out.")
                        .font(.system(size: 13))
                        .foregroundStyle(Surface.muted(scheme))
                }
                Spacer()
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(Surface.edge(scheme)).frame(height: 1)
            }

            VStack(spacing: 22) {
                VStack(alignment: .leading, spacing: 16) {
                    WelcomeRow(symbol: "trash", color: .softRose, title: "You stay in control",
                               detail: "Scanning only looks. Files move to the Trash after you select them, and History can put them back.")
                    WelcomeRow(symbol: "terminal", color: .softBlue, title: "Command-line tool",
                               detail: hasMole ? "Found. Caches and project build folders are included in Clean Up."
                               : "Not found. Without it, caches, build folders and Disk Usage are left out. To add it, run this in Terminal: \(command)") {
                        if !hasMole {
                            Button("Copy Command") {
                                Clipboard.copy(command)
                            }
                            .ledgerButton()
                            Button("Check Again") { hasMole = MoleCLI.isInstalled }
                                .ledgerButton()
                        }
                    }
                    WelcomeRow(symbol: "lock.open", color: .softGreen, title: "Full Disk Access (optional)", detail: accessDetail) {
                        if access.status != .granted {
                            Link("Open System Settings", destination: FullDiskAccess.settingsURL)
                                .foregroundStyle(Page.status.accent(scheme))
                        }
                    }
                }
                Button("Continue") { dismiss() }
                    .startAction()
            }
            .padding(28)
        }
        .cottonSheetBackground()
        .quittableSheet()
        .frame(width: 520)
    }

    private var accessDetail: LocalizedStringKey {
        switch access.status {
        case .granted: "Allowed. Roly can read protected folders."
        case .denied: "Not allowed. Some folders cannot be read or cleaned. You can allow it now or later in Settings."
        case .unknown: "Roly cannot tell. You can allow it in System Settings if some folders show as unreadable."
        }
    }
}

private struct WelcomeRow<Actions: View>: View {
    let symbol: String
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @ViewBuilder var actions: Actions
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            RowSymbol(name: symbol, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).foregroundStyle(Surface.ink(scheme))
                Text(detail).foregroundStyle(Surface.muted(scheme)).fixedSize(horizontal: false, vertical: true)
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
