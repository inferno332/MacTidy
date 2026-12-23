// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

@MainActor @Observable
final class NetworkUsageModel {
    private(set) var apps: [AppTraffic] = []
    private(set) var isMeasuring = false
    private(set) var hasMeasured = false
    private(set) var error: String?
    /// Knows the running apps, and quits them.
    let processes = ProcessesModel(scope: .panel)

    func measure() async {
        guard !isMeasuring else { return }
        isMeasuring = true
        defer { isMeasuring = false }
        await processes.refresh()
        do {
            apps = try await AppTraffic.measure(groups: processes.groups)
            hasMeasured = true
            error = nil
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }

    /// Measures again every 10 seconds. Ends when the task is cancelled, as it is when the page closes.
    func watchLive() async {
        while !Task.isCancelled {
            await measure()
            try? await Task.sleep(for: .seconds(10))
        }
    }
}

struct NetworkUsageCard: View {
    @State private var model = NetworkUsageModel()
    @State private var isLive = false
    @State private var request: StopRequest?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let muted = Surface.muted(scheme)

        ToolCard(title: String(localized: "Apps Using the Network"), note: note, symbol: "network", color: .softBlue) {
            if model.isMeasuring { ProgressView().controlSize(.small) }
            HStack(spacing: 6) {
                Text("Live")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(muted)
                    .accessibilityHidden(true)
                LedgerToggle(label: String(localized: "Live"), isOn: $isLive)
            }
            .help("Measures again every 10 seconds while this page is open")
            Button(model.hasMeasured ? "Measure Again" : "Measure") { Task { await model.measure() } }
                .ledgerButton()
                .disabled(model.isMeasuring || isLive)
        } content: {
            if let error = model.error { ErrorBanner(message: error) }
            StopResultBanner(model: model.processes, request: $request, padding: 0)
            if model.hasMeasured, model.apps.isEmpty {
                Text("No app is using the network")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(muted)
            }
            VStack(spacing: 0) {
                ForEach(model.apps.prefix(8)) { app in
                    NetworkUsageRow(app: app) { request = .init(name: app.group.name, process: app.group.main, force: $0) }
                }
            }
        }
        .stopConfirmation($request, model: model.processes)
        // Cancelled when the toggle turns off and when the page closes.
        .task(id: isLive) { if isLive { await model.watchLive() } }
    }

    private var note: String {
        isLive ? String(localized: "Measures every 10 seconds while this page is open.") : String(localized: "Measures for 1 second per click.")
    }
}

private struct NetworkUsageRow: View {
    let app: AppTraffic
    /// True means force.
    let stop: (Bool) -> Void
    @State private var showsReason = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        HStack(spacing: 10) {
            AppIcon(url: app.group.appURL, fallback: "gearshape", size: 20)
            Text(app.group.name)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Label(shortRate(Double(app.received)), systemImage: "arrow.down")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(muted)
                .frame(width: 100, alignment: .trailing)
            Label(shortRate(Double(app.sent)), systemImage: "arrow.up")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(muted)
                .frame(width: 100, alignment: .trailing)
        }
        .monospacedDigit()
        .padding(.vertical, 7)
        .padding(.horizontal, 4)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu { ProcessMenu(group: app.group, showReason: { showsReason = true }, stop: stop) }
        .popover(isPresented: $showsReason) { ProcessReason(group: app.group, startup: []).paperPopover() }
        .accessibilityElement(children: .combine)
    }
}
