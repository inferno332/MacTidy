// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The state of the Mac on one page: advice, readings and the heaviest apps, beside a paper map of
/// whichever reading was clicked.
struct StatusView: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let model: StatusModel
    let startup: StartupModel
    let processes: ProcessesModel
    let clean: CleanModel
    let appsSize: Int64
    let open: (Page) -> Void
    @AppStorage("processSortKey") private var sortKey = ProcessSort.Key.memory
    @State private var showsDisk = false
    @State private var focus = MapFocus()
    /// The app just clicked on the map.
    @State private var revealed: ProcessGroup.ID?

    var body: some View {
        let broken = startup.items.count(where: \.isProgramMissing)
        let newCount = startup.newLabels.count
        let topCount = processes.idleHelpers.isEmpty ? 8 : 5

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
                            subject: subject,
                            open: open
                        )

                        // Clean Swiss hairline Heaviest Processes list printed directly on the cotton sheet
                        AppUsageList(
                            model: processes,
                            search: "",
                            startup: startup.items,
                            revealed: $revealed,
                            focus: focus,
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
            PaperMapStage {
                VStack(spacing: 10) {
                    MapHeader(subject: subject, subjects: MapSubject.allCases)
                    if showsDisk {
                        StorageMap(clean: clean, appsSize: appsSize, focus: focus, open: open)
                    } else {
                        UsageMap(model: processes, startup: startup.items, measure: subject.wrappedValue == .cpu ? .cpu : .memory,
                                 focus: focus, reveal: reveal, openOthers: { open(.processes) })
                    }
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

    /// The list and the map show the same reading, except while the map shows the disk.
    private var subject: Binding<MapSubject> {
        Binding { showsDisk ? .disk : [.cpu, .power].contains(sortKey) ? .cpu : .memory } set: {
            showsDisk = $0 == .disk
            if $0 != .disk { sortKey = $0 == .cpu ? .cpu : .memory }
        }
    }

    private func reveal(_ id: ProcessGroup.ID) { revealed = id }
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
