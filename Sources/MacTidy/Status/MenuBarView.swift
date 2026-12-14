// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct MenuBarView: View {
    @Environment(ToolsModel.self) private var tools
    @Environment(\.openWindow) private var openWindow
    @State private var top: [ProcessGroup] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MetricCards()
            if !top.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Using the most CPU").font(.headline)
                    ForEach(top) { process in
                        HStack(spacing: 8) {
                            AppIcon(url: process.appURL, fallback: "gearshape", size: 18)
                            Text(process.name).lineLimit(1)
                            Spacer()
                            Text("\(Int(process.cpu.rounded()))%").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
                .card()
            }
            HStack {
                Label(tools.awake.isOn ? "Keeping Mac awake" : "Keep Mac Awake", systemImage: "cup.and.saucer")
                Spacer()
                AwakeMenu(awake: tools.awake)
            }
            ForEach(tools.volumes) { volume in
                HStack {
                    Label(volume.name, systemImage: "externaldrive").lineLimit(1)
                    Spacer()
                    Button("Eject") { Task { await tools.eject(volume) } }.disabled(tools.ejecting != nil)
                }
            }
            Divider()
            HStack {
                Button("Open MacTidy", action: showWindow)
                Button("Clean Screen") { CleanScreen.shared.start() }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .task {
            tools.refresh()
            top = Array(ProcessGroup.build((try? await ProcessList.current()) ?? []).sorted { $0.cpu > $1.cpu }.prefix(4))
        }
    }

    private func showWindow() {
        openWindow(id: "main")
        NSApp.activate()
    }
}
