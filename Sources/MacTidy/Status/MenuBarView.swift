// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct MenuBarView: View {
    @Environment(LiveModel.self) private var live
    @Environment(ToolsModel.self) private var tools
    @Environment(CaptureModel.self) private var capture
    let close: () -> Void
    /// Follows the processes for as long as the panel is open.
    @State private var processes = ProcessesModel(scope: .panel)
    @State private var ejectError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let advice = live.advice().first {
                AdviceRow(item: advice, open: open)
                Divider()
            }
            if let summary = capture.summary { Label(summary, systemImage: "record.circle").foregroundStyle(.orange).lineLimit(2) }
            MetricCards(open: open)
            TopProcessesCard(model: processes)
            Divider()
            HStack {
                Label(tools.awake.isOn ? tools.awake.status : String(localized: "Keep Mac Awake"), systemImage: "cup.and.saucer")
                Spacer()
                AwakeMenu(awake: tools.awake)
            }
            ForEach(tools.drives) { drive in
                HStack {
                    Label(drive.name, systemImage: "externaldrive").lineLimit(1)
                    Spacer()
                    Button("Eject") { eject(drive) }.disabled(tools.ejecting != nil)
                }
            }
            LastCleanUpRow { open(.clean) }
            if let message = ejectError ?? tools.awake.error { ErrorBanner(message: message) }
            Divider()
            HStack {
                Button("Open MacTidy") { open(nil) }
                Button("Clean Screen") { close(); CleanScreen.shared.start() }
                Spacer()
                Button("Settings", systemImage: "gearshape") { close(); PageRequest.shared.showSettings() }
                    .labelStyle(.iconOnly).help("Settings")
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .task { tools.refresh() }
        .task {
            processes.onRead = live.track
            await processes.watch()
        }
    }

    /// The model keeps one error for all tools, so take it right after this eject.
    private func eject(_ drive: MountedDrive) {
        Task {
            await tools.eject(drive)
            ejectError = tools.error
        }
    }

    private func open(_ page: Page?) {
        close()
        PageRequest.shared.show(page)
    }
}

/// The last thing MacTidy moved to the Trash, and the way to more.
private struct LastCleanUpRow: View {
    @Environment(HistoryStore.self) private var history
    let open: () -> Void

    var body: some View {
        HStack {
            Label {
                if let last = history.batches.first(where: { $0.size > 0 }) {
                    Text("\(bytes(last.size)) moved to the Trash \(last.date.formatted(.relative(presentation: .named)))").help(last.title)
                } else {
                    Text("Nothing cleaned up yet")
                }
            } icon: { Image(systemName: "trash") }
            .lineLimit(1)
            Spacer()
            Button("Clean Up", action: open)
        }
    }
}
