// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Tools installed with Homebrew. MacTidy shows them and offers the command; it removes nothing here.
struct CommandLineTools: View {
    @Environment(\.dismiss) private var dismiss
    @State private var tools: [HomebrewFormula]?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Command Line Tools").font(.title3.weight(.semibold))
                    Text("Installed with Homebrew. To remove one, run its command in Terminal. Homebrew deletes it permanently.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding(20)
            List {
                section(String(localized: "Installed by you"), (tools ?? []).filter(\.isRequested))
                section(String(localized: "Brought along by other tools"), (tools ?? []).filter { !$0.isRequested })
            }
            .frame(height: 400)
            .overlay {
                if let tools {
                    if tools.isEmpty { ContentUnavailableView("No command line tools", systemImage: "terminal", description: Text("Nothing was installed with Homebrew.")) }
                } else {
                    ProgressView()
                }
            }
        }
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
                Text(tool.name).lineLimit(1)
                Group {
                    if tool.neededBy.isEmpty {
                        Text(tool.version)
                    } else {
                        Text("\(tool.version), needed by \(tool.neededBy.formatted(.list(type: .and)))")
                    }
                }
                .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
            }
            Spacer()
            Text(bytes(tool.size)).monospacedDigit().foregroundStyle(.secondary)
            if let command = tool.uninstallCommand { CopyCommandButton(command: command) }
        }
        .padding(.vertical, 4)
        .contextMenu { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([tool.folder]) } }
    }
}
