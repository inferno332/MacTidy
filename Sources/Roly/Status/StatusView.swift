// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Calm Overview: live workshop hero, 5 borderless floating metric cards, and a single
/// full-width Heaviest Apps card with a quiet combined system footer.
struct StatusView: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let model: StatusModel
    let startup: StartupModel
    let processes: ProcessesModel
    let clean: CleanModel
    let updates: UpdatesModel
    let open: (Page) -> Void

    var body: some View {
        let broken = startup.items.count(where: \.isProgramMissing)
        let newCount = startup.newLabels.count
        let topCount = processes.idleHelpers.isEmpty ? 5 : 4

        VStack(spacing: 0) {
            OverviewHero(
                status: model.status,
                brokenStartupItems: broken,
                newStartupItems: newCount,
                open: open
            )
            if let error = model.error {
                ErrorBanner(message: error)
                    .padding(.horizontal, 24)
                    .padding(.top, 10)
            }
            OverviewTiles(
                status: model.status,
                brokenStartupItems: broken,
                newStartupItems: newCount,
                open: open
            )

            // Single full-width Heaviest Apps card (zero redundant right-hand ledger column)
            VStack(alignment: .leading, spacing: 0) {
                AppUsageList(model: processes, search: "", startup: startup.items, top: .init(count: topCount) { open(.processes) })
            }
            .padding(.bottom, 6)
            .background(Surface.card(scheme), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            StatusCombinedFooter(healthCapacity: model.status?.batteries?.first?.capacity)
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
}

private struct StatusCombinedFooter: View {
    let healthCapacity: Int?
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 18) {
            Text(verbatim: "NETWORK · \((live.connection ?? "OFFLINE").uppercased())")
            Text(verbatim: networkSpeed)
            Spacer(minLength: 12)
            Text(verbatim: batteryLabel)
            if let healthCapacity {
                Text(verbatim: "\(healthCapacity)% HEALTH")
            }
        }
        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
        .monospacedDigit()
        .foregroundStyle(Surface.muted(scheme))
        .padding(.horizontal, 28)
        .padding(.vertical, 10)
    }

    private var networkSpeed: String {
        guard let net = live.metrics?.network else { return "–" }
        return "↓ \(shortRate(net.bytesIn)) · ↑ \(shortRate(net.bytesOut))"
    }

    private var batteryLabel: String {
        guard let bat = live.metrics?.battery else { return "POWER · AC" }
        let cycles = live.details?.battery?.cycles
        return cycles.map { "BATTERY \(bat.percent)% · \($0) CYC" } ?? "BATTERY \(bat.percent)%"
    }
}
