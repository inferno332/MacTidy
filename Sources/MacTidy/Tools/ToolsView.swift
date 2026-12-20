// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct ToolsView: View {
    @Environment(ToolsModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            columns
        }
        .navigationSubtitle(model.awake.isOn ? model.awake.status : String(localized: "Quick utilities"))
    }

    private var columns: some View {
        // Clean flat Editorial Ledger layout replacing rounded macOS Form(.grouped) bubbles.
        GeometryReader { proxy in
            let isWide = proxy.size.width >= Self.twoColumnWidth
            ScrollView {
                Group {
                    if isWide {
                        HStack(alignment: .top, spacing: 36) {
                            VStack(alignment: .leading, spacing: 0) { local }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            VStack(alignment: .leading, spacing: 24) { network }
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 26) {
                            VStack(alignment: .leading, spacing: 0) { local }
                            VStack(alignment: .leading, spacing: 24) { network }
                        }
                    }
                }
                .frame(maxWidth: isWide ? 1140 : 900, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .refreshCommand(String(localized: "Refresh"), isEnabled: true, run: model.refresh)
        .onAppear(perform: model.refresh)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in model.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in model.refresh() }
    }

    /// Below this the speed test numbers wrap, so one column is better.
    private static let twoColumnWidth: CGFloat = 1040

    @Environment(\.colorScheme) private var scheme

    @ViewBuilder private var local: some View {
        let rule = Surface.edge(scheme)
        if let error = model.error ?? model.awake.error {
            ErrorBanner(message: error).padding(.bottom, 12)
        }
        LedgerSectionHeader(title: String(localized: "Local utilities"))
        ToolCard(title: String(localized: "Keep Mac Awake"), note: awakeNote, symbol: "cup.and.saucer", color: .softRose) {
            AwakeMenu(awake: model.awake)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        CleanScreenCard()
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        DesktopIconsCard(model: model)
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        if !model.drives.isEmpty {
            volumes
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        }
    }

    @ViewBuilder private var network: some View {
        let rule = Surface.edge(scheme)
        VStack(alignment: .leading, spacing: 0) {
            LedgerSectionHeader(title: String(localized: "Network"))
            SpeedTestCard(model: model)
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            NetworkUsageCard()
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        }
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
        ToolCard(title: String(localized: "External Drives"), note: String(localized: "Eject before you unplug."),
                 symbol: "externaldrive", color: .softTeal) {
            if model.drives.count > 1 { Button("Eject All") { Task { await model.ejectAll() } }.ledgerButton().disabled(model.ejecting != nil) }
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
                    Button("Eject") { Task { await model.eject(drive) } }.ledgerButton().disabled(model.ejecting != nil).help("Eject \(drive.name)")
                }
            }
        }
    }
}
