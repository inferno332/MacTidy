// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct ToolsView: View {
    @Environment(ToolsModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let error = model.error ?? model.awake.error { ErrorBanner(message: error) }
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        ToolCard(title: String(localized: "Keep Mac Awake"), note: awakeNote, symbol: "cup.and.saucer.fill", color: .brown) {
                            AwakeMenu(awake: model.awake)
                        }
                        CleanScreenCard()
                    }
                    GridRow {
                        DesktopIconsCard(model: model)
                        volumes
                    }
                }
                SpeedTestCard(model: model)
                NetworkUsageCard()
            }
            .padding(20)
        }
        .navigationSubtitle(model.awake.isOn ? model.awake.status : String(localized: "Quick utilities"))
        .refreshCommand(String(localized: "Refresh"), isEnabled: true, run: model.refresh)
        .onAppear(perform: model.refresh)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in model.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in model.refresh() }
    }

    private var awakeNote: String {
        guard model.awake.isOn else {
            return model.awake.letsScreenSleep
                ? String(localized: "The Mac keeps working while the screen may turn off. Closing the lid still puts it to sleep.")
                : String(localized: "The screen stays on while you download files or present. Closing the lid still puts it to sleep.")
        }
        if model.awake.isPaused { return String(localized: "Paused at \(AwakePolicy.lowBatteryPercent)% battery. Resumes when you plug in.") }
        guard let end = model.awake.end else { return String(localized: "On until you turn it off.") }
        return String(localized: "On until \(end.formatted(date: .omitted, time: .shortened)).")
    }

    private var volumes: some View {
        ToolCard(title: String(localized: "External Drives"), note: model.drives.isEmpty ? String(localized: "No drives connected.") : String(localized: "Eject before you unplug."),
                 symbol: "externaldrive.fill", color: .gray) {
            if model.drives.count > 1 { Button("Eject All") { Task { await model.ejectAll() } }.disabled(model.ejecting != nil) }
        } content: {
            ForEach(model.drives) { drive in
                HStack {
                    VStack(spacing: 4) {
                        ForEach(drive.volumes) { volume in
                            HStack {
                                Text(volume.name).lineLimit(1)
                                Spacer()
                                Text("\(bytes(volume.free)) left").foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                    }
                    Button("Eject") { Task { await model.eject(drive) } }.disabled(model.ejecting != nil).help("Eject \(drive.name)")
                }
            }
        }
    }
}
