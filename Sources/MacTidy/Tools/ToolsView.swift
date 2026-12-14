// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct ToolsView: View {
    @Environment(ToolsModel.self) private var model
    @State private var isAskingDesktop = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let error = model.error ?? model.awake.error { ErrorBanner(message: error) }
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        ToolCard(title: String(localized: "Keep Mac Awake"), note: awakeNote, symbol: "cup.and.saucer.fill", color: .brown) {
                            AwakeMenu(awake: model.awake)
                        }
                        ToolCard(title: String(localized: "Clean Screen"), note: String(localized: "Blacks out the screen and locks the keys so you can wipe them. Esc to exit."),
                                 symbol: "bubbles.and.sparkles.fill", color: .cyan) {
                            Button("Start") { CleanScreen.shared.start() }
                        }
                    }
                    GridRow {
                        ToolCard(title: String(localized: "Desktop Icons"), note: model.hidesDesktop ? String(localized: "Hidden. The files are still in your Desktop folder.") : String(localized: "Hide them while you share your screen."),
                                 symbol: "menubar.dock.rectangle", color: .indigo) {
                            Button(model.hidesDesktop ? "Show…" : "Hide…") { isAskingDesktop = true }
                        }
                        volumes
                    }
                }
                speed
                traffic
            }
            .padding(20)
        }
        .navigationSubtitle(model.awake.isOn ? "Keeping Mac awake" : "Quick utilities")
        .refreshCommand(String(localized: "Refresh"), isEnabled: true, run: model.refresh)
        .onAppear(perform: model.refresh)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in model.refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in model.refresh() }
        .confirmationDialog(model.hidesDesktop ? "Show desktop icons again?" : "Hide desktop icons?", isPresented: $isAskingDesktop) {
            Button(model.hidesDesktop ? "Show" : "Hide") { Task { await model.setDesktopHidden(!model.hidesDesktop) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Finder will restart and its open windows will close.")
        }
    }

    private var awakeNote: String {
        guard model.awake.isOn else { return String(localized: "The screen stays on while you download files or present.") }
        guard let end = model.awake.end else { return String(localized: "On until you turn it off.") }
        return String(localized: "On until \(end.formatted(date: .omitted, time: .shortened)).")
    }

    private var volumes: some View {
        ToolCard(title: String(localized: "External Drives"), note: model.volumes.isEmpty ? String(localized: "No drives connected.") : String(localized: "Eject before you unplug."),
                 symbol: "externaldrive.fill", color: .gray) { EmptyView() } content: {
            ForEach(model.volumes) { volume in
                HStack {
                    Text(volume.name).lineLimit(1)
                    Spacer()
                    Text("\(bytes(volume.free)) left").foregroundStyle(.secondary).monospacedDigit()
                    Button("Eject") { Task { await model.eject(volume) } }.disabled(model.ejecting != nil)
                }
            }
        }
    }

    private var speed: some View {
        ToolCard(title: String(localized: "Network Speed Test"), note: String(localized: "Uses Apple's tool and servers. Takes about 15 seconds and uses data."),
                 symbol: "speedometer", color: .green) {
            if model.isTestingSpeed { ProgressView().controlSize(.small) }
            Button(model.speed == nil ? "Measure" : "Measure Again") { Task { await model.testSpeed() } }.disabled(model.isTestingSpeed)
        } content: {
            if let speed = model.speed {
                HStack(spacing: 40) {
                    figure(String(localized: "Download"), megabits(speed.download), "Mbps", .indigo)
                    figure(String(localized: "Upload"), megabits(speed.upload), "Mbps", .pink)
                    if let latency = speed.latency { figure(String(localized: "Latency"), Int(latency).formatted(), "ms", .orange) }
                }
            }
            if !model.addresses.isEmpty {
                FlowLayout(spacing: 16) {
                    ForEach(model.addresses) { item in
                        HStack(spacing: 6) {
                            Text(item.isTunnel ? "VPN (\(item.interface))" : item.interface).foregroundStyle(.secondary)
                            Text(item.address).monospacedDigit().textSelection(.enabled)
                        }
                        .font(.callout)
                    }
                }
            }
        }
    }

    private var traffic: some View {
        ToolCard(title: String(localized: "Apps Using the Network"), note: String(localized: "Measures for 1 second per click."), symbol: "network", color: .blue) {
            if model.isMeasuringTraffic { ProgressView().controlSize(.small) }
            Button(model.traffic.isEmpty ? "Measure" : "Measure Again") { Task { await model.measureTraffic() } }.disabled(model.isMeasuringTraffic)
        } content: {
            if !model.traffic.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
                    ForEach(model.traffic.prefix(8)) { app in
                        GridRow {
                            Text(app.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            Label(shortRate(Double(app.received)), systemImage: "arrow.down").gridColumnAlignment(.trailing)
                            Label(shortRate(Double(app.sent)), systemImage: "arrow.up").gridColumnAlignment(.trailing)
                        }
                        .monospacedDigit()
                    }
                }
            }
        }
    }

    private func megabits(_ value: Double) -> String { (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) }

    private func figure(_ name: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(.title, design: .rounded, weight: .semibold)).foregroundStyle(color).monospacedDigit()
                Text(unit).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
