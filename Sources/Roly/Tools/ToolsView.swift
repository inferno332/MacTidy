// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct ToolsView: View {
    let startup: StartupModel
    @Binding var page: Page
    @Environment(ToolsModel.self) private var model
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    @AppStorage("systemTableExpanded") private var isTableExpanded = false

    var body: some View {
        SlidingCottonSheet(mode: isTableExpanded ? .expandedTable : .split) {
            VStack(spacing: 0) {
                LedgerPageStrip {
                    SystemSubPicker(page: $page)
                } trailing: {
                    HStack(spacing: 6) {
                        CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                        LedgerRefreshButton(title: String(localized: "Refresh drives and addresses"), isEnabled: true, action: model.refresh)
                    }
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                }

                columns
            }
        } wideStage: {
            SystemScene(startup: startup, page: $page)
        }
        .refreshCommand(String(localized: "Refresh"), isEnabled: true, run: model.refresh)
        .onAppear(perform: model.refresh)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in model.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in model.refresh() }
    }

    private var columns: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width >= Self.twoColumnWidth
            ScrollView {
                Group {
                    if isWide {
                        HStack(alignment: .top, spacing: 32) {
                            VStack(alignment: .leading, spacing: 0) {
                                network
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)

                            VStack(alignment: .leading, spacing: 0) {
                                local
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, 24)
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            network
                            local
                        }
                        .besideArtwork(maxWidth: 880)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 24)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private static let twoColumnWidth: CGFloat = 960

    @ViewBuilder private var local: some View {
        let rule = Surface.hairline(scheme)
        if let error = model.error ?? model.awake.error {
            ErrorBanner(message: error)
                .padding(.top, 14)
        }
        LedgerSectionHeader(title: String(localized: "Local utilities"))

        ToolCard(title: String(localized: "Keep Mac Awake"), note: awakeNote, symbol: "cup.and.saucer", color: .softRose) {
            AwakeMenu(awake: model.awake)
        }
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        CleanScreenCard()
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        DesktopIconsCard(model: model)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

        if !model.drives.isEmpty {
            volumes
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        }
    }

    @ViewBuilder private var network: some View {
        let rule = Surface.hairline(scheme)
        LedgerSectionHeader(title: String(localized: "Network"))
        SpeedTestCard(model: model)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        NetworkUsageCard()
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        liveConnection
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
    }

    private var liveConnection: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let connection = live.connection ?? String(localized: "Offline")
        let net = live.metrics?.network

        return ToolCard(
            title: String(localized: "Live Connection"),
            note: String(localized: "Current connection and real-time throughput."),
            symbol: "wifi",
            color: .softBlue
        ) {
            Text(connection.uppercased())
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(live.connection != nil ? Surface.ok(scheme) : muted)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    live.connection != nil ? Surface.tintWash(Surface.ok(scheme), scheme) : Color.clear,
                    in: RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)
                        .strokeBorder(live.connection != nil ? Surface.ok(scheme).opacity(0.65) : Surface.edge(scheme), lineWidth: 1)
                }
        } content: {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Download").uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(muted)
                    Text(verbatim: net.map { "↓ \(shortRate($0.bytesIn))" } ?? "–")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(ink)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Upload").uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(muted)
                    Text(verbatim: net.map { "↑ \(shortRate($0.bytesOut))" } ?? "–")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(ink)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 2)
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
        let muted = Surface.muted(scheme)

        return ToolCard(
            title: String(localized: "External Drives"),
            note: String(localized: "Eject before you unplug."),
            symbol: "externaldrive",
            color: .softTeal
        ) {
            if model.drives.count > 1 { Button("Eject All") { Task { await model.ejectAll() } }.ledgerButton().disabled(model.ejecting != nil) }
        } content: {
            VStack(spacing: 0) {
                ForEach(model.drives) { drive in
                    HStack(spacing: 12) {
                        VStack(spacing: 3) {
                            ForEach(drive.volumes) { volume in
                                HStack {
                                    Text(volume.name)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(volume.isReadOnly ? String(localized: "Read-only") : String(localized: "\(bytes(volume.free)) left"))
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(muted)
                                        .monospacedDigit()
                                }
                            }
                        }
                        Button("Eject") { Task { await model.eject(drive) } }
                            .ledgerButton()
                            .disabled(model.ejecting != nil)
                            .help("Eject \(drive.name)")
                    }
                    .padding(.vertical, 8)
                    .overlay(alignment: .top) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }
                }
            }
        }
    }
}
