// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt
import TidyCore

/// Editorial Ledger (Direction 1) Overview: full-bleed torn-paper hero, 5-column ruled ledger
/// strip, and open 2-column broadsheet body (`HEAVIEST APPS` | `WORKSHOP LEDGER`).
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
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let broken = startup.items.count(where: \.isProgramMissing)
        let newCount = startup.newLabels.count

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

            // Open 2-column broadsheet body (zero rounded card wrappers!)
            HStack(alignment: .top, spacing: 0) {
                // Left 64%: Heaviest apps
                VStack(alignment: .leading, spacing: 0) {
                    AppUsageList(model: processes, search: "", startup: startup.items, top: .init(count: 5) { open(.processes) })
                    Spacer(minLength: 8)
                    HStack {
                        Text(networkLabel)
                        Spacer()
                        Text(networkSpeed)
                    }
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(muted)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 14)
                    .padding(.top, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(rule).frame(width: 1)
                }

                // Right 36%: Workshop Ledger
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("WORKSHOP LEDGER")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(ink)
                        Spacer()
                        Button { open(.clean) } label: {
                            Text("Run scan")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(ink)
                                .underline()
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(strongRule).frame(height: 1.5)
                    }

                    LedgerModuleRow(
                        icon: .dustBall,
                        title: String(localized: "Clean Up"),
                        detail: clean.totalSize > 0 ? bytes(clean.totalSize) : String(localized: "Not scanned yet"),
                        stamp: nil,
                        stampStyle: .neutral
                    ) { open(.clean) }

                    LedgerModuleRow(
                        icon: .parcel,
                        title: String(localized: "Updates"),
                        detail: updates.pendingCount == 0 ? String(localized: "Up to date") : nil,
                        stamp: updates.pendingCount > 0 ? "\(updates.pendingCount) WAITING" : nil,
                        stampStyle: .warn
                    ) { open(.updates) }

                    LedgerModuleRow(
                        icon: .alarmClock,
                        title: String(localized: "Startup Items"),
                        detail: nil,
                        stamp: broken > 0 ? "\(broken) BROKEN" : newCount > 0 ? "\(newCount) NEW" : String(localized: "HEALTHY"),
                        stampStyle: (broken > 0 || newCount > 0) ? .warn : .ok
                    ) { open(.startup) }

                    LedgerModuleRow(
                        icon: .drawer,
                        title: String(localized: "Disk Usage"),
                        detail: live.metrics?.disk.map {
                            let free = shortBytes(Double($0.free))
                            let total = shortBytes(Double($0.total))
                            return "\(free.number) / \(total.number) \(total.unit)"
                        } ?? "–",
                        stamp: nil,
                        stampStyle: .neutral
                    ) { open(.disk) }

                    LedgerModuleRow(
                        icon: .oilCan,
                        title: String(localized: "Maintenance"),
                        detail: String(localized: "Idle"),
                        stamp: nil,
                        stampStyle: .neutral
                    ) { open(.maintenance) }

                    Spacer(minLength: 8)
                    HStack {
                        Text(batteryLabel)
                        Spacer()
                        Text(batteryHealth)
                    }
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(muted)
                    .padding(.bottom, 14)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 24)
                .frame(width: 390, alignment: .topLeading)
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbarBackground(Surface.tabRail(scheme), for: .windowToolbar)
        .navigationSubtitle(subtitle)
        .refreshCommand(String(localized: "Check Again"), isEnabled: !model.isLoading) { Task { await model.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await startup.load() } }
        .onAppear { live.showsDetails = true }
        .onDisappear { live.showsDetails = false }
        .task { await processes.watch() }
        .task {
            await startup.load()
            if model.status == nil { await model.refresh() }
        }
    }

    private var networkLabel: String {
        "NETWORK · \((live.connection ?? "OFFLINE").uppercased())"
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

    private var batteryHealth: String {
        model.status?.batteries?.first?.capacity.map { "\($0)% HEALTH" } ?? ""
    }

    private var subtitle: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(version.majorVersion).\(version.minorVersion)"
    }
}

private struct LedgerModuleRow: View {
    enum StampStyle { case neutral, warn, ok }
    let icon: ArtObject
    let title: String
    let detail: String?
    let stamp: String?
    let stampStyle: StampStyle
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let ok = Surface.ok(scheme)

        Button(action: action) {
            HStack(spacing: 10) {
                PixelBadgeView(icon: icon)
                    .frame(width: 18, height: 18)
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(ink)
                Spacer(minLength: 6)
                if let stamp {
                    Text(stamp)
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .tracking(0.4)
                        .foregroundStyle(stampStyle == .warn ? warnFg : ok)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background {
                            if stampStyle == .warn {
                                warn
                            } else {
                                Rectangle().strokeBorder(ok, lineWidth: 1)
                            }
                        }
                } else if let detail {
                    Text(detail)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(muted)
                }
            }
            .padding(.vertical, 12.5)
            .padding(.horizontal, 4)
            .background(isHovered ? ink.opacity(0.04) : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle().fill(rule).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
