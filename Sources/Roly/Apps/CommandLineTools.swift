// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Tools installed with Homebrew. Roly shows them and offers the command; it removes nothing here.
struct CommandLineTools: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var tools: [HomebrewFormula]?

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Command Line Tools")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ink)
                    Text("Installed with Homebrew. To remove one, run its command in Terminal. Homebrew deletes it permanently.")
                        .font(.callout)
                        .foregroundStyle(muted)
                }
                Spacer()
                Button("Close") { dismiss() }
                    .ledgerButton()
                    .keyboardShortcut(.cancelAction)
            }
            .padding(20)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
            }
            List {
                section(String(localized: "Installed by you"), (tools ?? []).filter(\.isRequested))
                section(String(localized: "Brought along by other tools"), (tools ?? []).filter { !$0.isRequested })
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(height: 400)
            .overlay {
                if let tools {
                    if tools.isEmpty { ContentUnavailableView("No command line tools", systemImage: "terminal", description: Text("Nothing was installed with Homebrew.")) }
                } else {
                    ProgressView()
                }
            }
        }
        .cottonSheetBackground()
        .quittableSheet()
        .frame(width: 640)
        .task { tools = await HomebrewFormula.installed() }
    }

    @ViewBuilder private func section(_ title: String, _ tools: [HomebrewFormula]) -> some View {
        if !tools.isEmpty {
            Section("\(title), \(bytes(tools.reduce(0) { $0 + $1.size }))") { ForEach(tools, content: row) }
        }
    }

    private func row(_ tool: HomebrewFormula) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading) {
                Text(tool.name).foregroundStyle(Surface.ink(scheme)).lineLimit(1)
                Group {
                    if tool.neededBy.isEmpty {
                        Text(tool.version)
                    } else {
                        Text("\(tool.version), needed by \(tool.neededBy.formatted(.list(type: .and)))")
                    }
                }
                .font(.callout).foregroundStyle(Surface.muted(scheme)).lineLimit(1).truncationMode(.tail)
            }
            Spacer()
            Text(bytes(tool.size)).monospacedDigit().foregroundStyle(Surface.muted(scheme))
            if let command = tool.uninstallCommand { CopyCommandButton(command: command) }
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.clear)
        .contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([tool.folder]) } }
    }
}
