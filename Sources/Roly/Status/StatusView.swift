// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Full-sheet Overview ("The Archivist's Cotton Sheet"): one unbroken cotton / Charcoal Rag page
/// with Swiss hairline typography & live metrics on the left and Roly's full-height torn-paper
/// studio alcove on the right — zero horizontal banner cut, zero floating rounded boxes.
struct StatusView: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let model: StatusModel
    let startup: StartupModel
    let processes: ProcessesModel
    let clean: CleanModel
    let updates: UpdatesModel
    let open: (Page) -> Void
    @AppStorage(CleanModel.lastReadyBytesKey) private var lastReadyBytes = 0

    var body: some View {
        let broken = startup.items.count(where: \.isProgramMissing)
        let newCount = startup.newLabels.count
        let topCount = processes.idleHelpers.isEmpty ? 6 : 4
        let metrics = live.metrics

        SlidingCottonSheet(mode: .split) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        OverviewHero(
                            status: model.status,
                            brokenStartupItems: broken,
                            newStartupItems: newCount,
                            open: open
                        )

                        if let error = model.error {
                            ErrorBanner(message: error)
                                .padding(.horizontal, 28)
                                .padding(.bottom, 12)
                        }

                        OverviewTiles(
                            status: model.status,
                            brokenStartupItems: broken,
                            newStartupItems: newCount,
                            open: open
                        )

                        // Clean Swiss hairline Heaviest Processes list printed directly on the cotton sheet
                        AppUsageList(
                            model: processes,
                            search: "",
                            startup: startup.items,
                            compactColumns: true,
                            top: .init(count: topCount) { open(.processes) }
                        )
                        .padding(.top, 8)
                        .padding(.bottom, 14)
                    }
                    .besideArtwork(maxWidth: 920)
                }

                Rectangle()
                    .fill(Surface.hairline(scheme))
                    .frame(height: 1)
                    .padding(.horizontal, 28)

                StatusCombinedFooter(status: model.status)
            }
            .besideArtwork(maxWidth: 920)
        } wideStage: {
            CottonOverviewStage(
                cpuPercent: metrics?.cpuPercent ?? 0,
                memoryPercent: metrics?.memory?.percent ?? 0,
                diskPercent: metrics?.disk?.percent ?? 0,
                labels: labels
            ) { part in
                switch part {
                case .cpu, .memory:
                    open(.processes)
                case .disk:
                    open(.disk)
                case .roly, .parcels:
                    open(.clean)
                case .papers:
                    open(.updates)
                }
            }
        }
        .refreshCommand(String(localized: "Check Again"), isEnabled: !model.isLoading) { Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await startup.load() } }
        .onAppear { live.showsDetails = true }
        .onDisappear { live.showsDetails = false }
        .task { await processes.watch(interval: .seconds(5)) }
        .task {
            await startup.load()
            if model.status == nil { await model.refresh() }
        }
    }

    /// What the last scan and the last check found, on the things around Roly.
    private var labels: [OfficePart: SceneItem] {
        // The same number as the Clean Up tab shows, which changes as apps open and quit.
        let ready = clean.hasScanned ? clean.readySize : Int64(lastReadyBytes)
        var labels = [OfficePart.parcels: SceneItem(
            id: "clean", title: Page.clean.title, detail: ready > 0 ? bytes(ready) : "")]
        if updates.pendingCount > 0 {
            labels[.papers] = SceneItem(id: "updates", title: Page.updates.title, detail: updates.pendingCount.formatted())
        }
        return labels
    }
}

private struct StatusCombinedFooter: View {
    let status: SystemStatus?
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let capacity = status?.batteries?.first?.capacity
        HStack(spacing: 0) {
            FooterReading(title: String(localized: "Network")) {
                Text(verbatim: "\(String(localized: "Network")) · \(live.connection ?? String(localized: "Offline"))".uppercased())
                Text(verbatim: networkSpeed)
            } details: {
                NetworkDetails(connection: live.connection, peakReceived: live.peakReceived, peakSent: live.peakSent)
            }
            Spacer(minLength: 0)
            FooterReading(title: live.metrics?.battery == nil ? String(localized: "Power") : String(localized: "Battery")) {
                Text(verbatim: batteryLabel)
                if let capacity { Text(verbatim: String(localized: "\(capacity)% health").uppercased()) }
            } details: {
                if let battery = live.metrics?.battery {
                    BatteryDetails(battery: battery, details: live.details?.battery, capacity: capacity)
                    Divider()
                }
                AccessoryDetails(devices: status?.bluetooth ?? [])
            }
        }
        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
        .monospacedDigit()
        .lineLimit(1)
        .foregroundStyle(Surface.muted(scheme))
        // The readings have padding of their own, so their text lines up with the page.
        .padding(.horizontal, 20)
        .padding(.vertical, 4)
    }

    private var networkSpeed: String {
        guard let net = live.metrics?.network else { return "–" }
        return "↓ \(shortRate(net.bytesIn)) · ↑ \(shortRate(net.bytesOut))"
    }

    private var batteryLabel: String {
        guard let bat = live.metrics?.battery else { return String(localized: "Mains power").uppercased() }
        let cycles = live.details?.battery?.cycles
        let charge = "\(String(localized: "Battery")) \(bat.percent)%"
        return (cycles.map { "\(charge) · " + String(localized: "\($0) cycles") } ?? charge).uppercased()
    }
}

/// One end of the footer. A click shows everything Roly knows about it.
private struct FooterReading<Label: View, Details: View>: View {
    let title: String
    @ViewBuilder let label: Label
    @ViewBuilder let details: Details
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 16) { label }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Surface.ink(scheme).opacity(isHovered || isOpen ? 0.07 : 0), in: .rect(cornerRadius: Radius.control, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityHint("Shows details")
        .popover(isPresented: $isOpen, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.headline)
                details
            }
            .padding(16)
            .frame(width: 320, alignment: .leading)
            .paperPopover()
        }
    }
}
