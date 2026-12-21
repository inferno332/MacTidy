// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyArt
import TidyCore

struct MenuBarView: View {
    @Environment(LiveModel.self) private var live
    @Environment(ToolsModel.self) private var tools
    @Environment(CaptureModel.self) private var capture
    @Environment(\.colorScheme) private var scheme
    let close: () -> Void
    /// Follows the processes for as long as the panel is open.
    @State private var processes = ProcessesModel(scope: .panel)
    @State private var ejectError: String?

    var body: some View {
        let firstAdvice = live.advice().first
        let isAlert = firstAdvice != nil
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let paper = Surface.page(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let ok = Surface.ok(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        VStack(alignment: .leading, spacing: 0) {
            // 1. Full-bleed HUD header with live Roly & flat stamp badge
            HStack(spacing: 10) {
                RolyView(rolyPose(advice: firstAdvice), animates: false)
                    .frame(width: 54, height: 40)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(verbatim: "MacTidy")
                            .font(.system(size: 13.5, weight: .heavy))
                            .tracking(-0.2)
                            .foregroundStyle(ink)
                        Text(isAlert ? "CHECK" : "HEALTHY")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .tracking(0.4)
                            .foregroundStyle(isAlert ? warnFg : ok)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background {
                                if isAlert {
                                    warn
                                } else {
                                    Rectangle().strokeBorder(ok, lineWidth: 1)
                                }
                            }
                    }
                    Text(firstAdvice?.title ?? String(localized: "Everything is running smoothly."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Button { open(.clean) } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(paper)
                        .frame(width: 26, height: 26)
                        .background(ink)
                }
                .buttonStyle(.plain)
                .help("Open Clean Up")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(alignment: .top) {
                if isAlert { Rectangle().fill(warn).frame(height: 2) }
            }
            .overlay(alignment: .bottom) { Rectangle().fill(strongRule).frame(height: 1.5) }

            if let advice = firstAdvice {
                AdviceRow(item: advice, open: open)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            }

            if let summary = capture.summary {
                Label(summary, systemImage: "record.circle")
                    .font(.system(size: 11.5))
                    .foregroundStyle(warn)
                    .lineLimit(2)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            }

            // 2. Full-bleed 2-column ruled metrics grid
            MetricCards(open: open)

            // 3. Full-bleed top processes band
            TopProcessesCard(model: processes)

            // 4. Full-bleed quick utilities band
            VStack(spacing: 0) {
                HStack {
                    Label(tools.awake.isOn ? tools.awake.status : String(localized: "Keep Mac Awake"), systemImage: "cup.and.saucer")
                        .font(.system(size: 12))
                        .foregroundStyle(ink)
                    Spacer()
                    AwakeMenu(awake: tools.awake)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                ForEach(tools.drives) { drive in
                    HStack {
                        Label(drive.name, systemImage: "externaldrive")
                            .font(.system(size: 12))
                            .foregroundStyle(ink)
                            .lineLimit(1)
                        Spacer()
                        Button("Eject") { eject(drive) }.ledgerButton().disabled(tools.ejecting != nil)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
                }

                LastCleanUpRow { open(.clean) }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            }

            if let message = ejectError ?? tools.awake.error {
                ErrorBanner(message: message, showsFrame: false)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            }

            // 5. Full-bleed footer action strip
            HStack(spacing: 8) {
                Button("Open MacTidy") { open(nil) }
                    .ledgerPrimaryButton(compact: true)
                Button("Clean Screen") { close(); CleanScreen.shared.start() }
                    .ledgerButton()
                Spacer()
                Button("Settings", systemImage: "gearshape") { close(); PageRequest.shared.showSettings() }
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Settings")
                Button("Quit") { NSApp.terminate(nil) }
                    .ledgerGhostButton(compact: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Surface.tabRail(scheme))
        }
        .frame(width: 388)
        .fixedSize(horizontal: false, vertical: true)
        .background(paper)
        .overlay { Rectangle().strokeBorder(strongRule, lineWidth: 1) }
        .task { tools.refresh() }
        .task {
            processes.onRead = live.track
            await processes.watch()
        }
    }

    private func rolyPose(advice: HealthAdvice?) -> RolyPose {
        guard let advice else { return .idle }
        return switch advice {
        case .overheating, .memoryPressure, .diskAlmostFull, .driveFailing: .worried
        default: .discovering
        }
    }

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
    @Environment(\.colorScheme) private var scheme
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
            .font(.system(size: 11.5))
            .foregroundStyle(Surface.muted(scheme))
            .lineLimit(1)
            Spacer()
            Button("Clean Up", action: open).ledgerButton()
        }
    }
}
