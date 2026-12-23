// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Makes a flat editorial ledger cell clickable to open detailed readings without lifting it
/// out of the 1 pt ruled grid.
struct TileButton<Label: View, Details: View>: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @ViewBuilder let label: Label
    @ViewBuilder let details: Details
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { isOpen.toggle() } label: {
            label
                .background(isHovered || isOpen ? Surface.ink(scheme).opacity(0.05) : Color.clear)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(Surface.muted(scheme).opacity(isHovered || isOpen ? 0.95 : 0.34))
                        .padding(.trailing, 8)
                        .padding(.bottom, 6)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityHint("Shows details")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title).font(.headline)
                    Spacer(minLength: 8)
                    if let actionTitle, let action {
                        Button(actionTitle) {
                            isOpen = false
                            action()
                        }
                        .ledgerGhostButton(compact: true)
                    }
                }
                details
            }
            .padding(16)
            .frame(width: 320, alignment: .leading)
        }
    }
}

struct DetailRow: View {
    let name: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

struct MemoryDetails: View {
    let memory: DetailMetrics.Memory

    var body: some View {
        SegmentBar(segments: [
            .init(name: String(localized: "Apps"), value: memory.app, color: .softRose),
            .init(name: String(localized: "System"), value: memory.wired, color: .softRose.opacity(0.7)),
            .init(name: String(localized: "Compressed"), value: memory.compressed, color: .softRose.opacity(0.45)),
            .init(name: String(localized: "Cached files"), value: memory.cached, color: .softRose.opacity(0.25)),
            .init(name: String(localized: "Free"), value: memory.free, color: .primary.opacity(0.1)),
        ], format: memoryBytes)
        Divider()
        DetailRow(name: String(localized: "Used"), value: memoryBytes(memory.used))
        DetailRow(name: String(localized: "Total"), value: memoryBytes(memory.total))
        DetailRow(name: String(localized: "Swap on disk"), value: memoryBytes(memory.swapUsed))
    }
}

struct StorageDetails: View {
    let disk: LiveMetrics.Usage
    @State private var snapshots: Int?
    @State private var hasChecked = false

    var body: some View {
        FillBar(value: disk.percent / 100, color: .softTeal)
        DetailRow(name: String(localized: "Used"), value: bytes(disk.used))
        DetailRow(name: String(localized: "Free"), value: bytes(disk.free))
        DetailRow(name: String(localized: "Of that, cleared by macOS when needed"), value: bytes(disk.purgeable))
        DetailRow(name: String(localized: "Total"), value: bytes(disk.total))
        Divider()
        DetailRow(name: String(localized: "Time Machine snapshots"), value: snapshots.map { $0.formatted() } ?? (hasChecked ? "–" : "…"))
            .task {
                snapshots = await LocalSnapshots.count()
                hasChecked = true
            }
        ConnectedDrives()
    }
}

/// A view of its own, so the drives are read when the popover opens and not with every redraw of the tile.
private struct ConnectedDrives: View {
    @State private var drives = Self.connected()

    var body: some View {
        if !drives.isEmpty {
            Divider()
            ForEach(drives) { drive in
                HStack {
                    VStack {
                        ForEach(drive.volumes) { volume in
                            DetailRow(name: volume.name, value: String(localized: "\(bytes(volume.free)) free of \(bytes(volume.total))"))
                        }
                    }
                    if drive.volumes.contains(where: \.isEjectable) {
                        Button("Eject", systemImage: "eject.fill") { eject(drive) }
                            .labelStyle(.iconOnly).ledgerGhostButton(compact: true).help("Eject \(drive.name)")
                    }
                }
            }
        }
    }

    private static func connected() -> [MountedDrive] { MountedDrive.group(MountedVolume.others().filter { $0.total > 0 }) }

    private func eject(_ drive: MountedDrive) {
        // Waits for pending writes, so keep it off the main thread.
        Task.detached {
            try? NSWorkspace().unmountAndEjectDevice(at: drive.volumes[0].url)
            await MainActor.run { drives = Self.connected() }
        }
    }
}

struct BatteryDetails: View {
    let battery: LiveMetrics.Battery
    let details: DetailMetrics.Battery?
    let capacity: Int?
    let devices: [SystemStatus.Device]

    var body: some View {
        DetailRow(name: String(localized: "Charge"), value: "\(battery.percent)%")
        if let capacity { DetailRow(name: String(localized: "Health"), value: "\(capacity)%") }
        if let condition = details?.condition { DetailRow(name: String(localized: "Condition"), value: condition.text) }
        if let cycles = details?.cycles { DetailRow(name: String(localized: "Charge cycles"), value: cycles.formatted()) }
        if let heat = details?.temperature { DetailRow(name: String(localized: "Temperature"), value: Temperature.text(heat)) }
        if let volts = details?.voltage { DetailRow(name: String(localized: "Voltage"), value: String(localized: "\(volts.formatted(.number.precision(.fractionLength(2)))) V")) }
        DetailRow(name: String(localized: "Low Power Mode"), value: ProcessInfo.processInfo.isLowPowerModeEnabled ? String(localized: "On") : String(localized: "Off"))
        if let minutes = details?.minutesLeft, !battery.isFull {
            DetailRow(name: battery.isCharging ? String(localized: "Time until full") : String(localized: "Time left"), value: duration(minutes))
        }
        Divider()
        if let power = details?.inputWatts { DetailRow(name: String(localized: "From the charger"), value: watts(power)) }
        if let power = details?.chargerWatts { DetailRow(name: String(localized: "Charger can give"), value: watts(Double(power))) }
        if let power = details?.watts {
            DetailRow(name: power >= 0 ? String(localized: "Into the battery") : String(localized: "Out of the battery"), value: watts(abs(power)))
        }
        if let power = details?.systemWatts { DetailRow(name: String(localized: "Used by the Mac"), value: watts(power)) }
        let connected = devices.filter(\.connected)
        if !connected.isEmpty {
            Divider()
            Text("Connected devices").font(.callout.weight(.semibold))
            ForEach(Array(connected.enumerated()), id: \.offset) { _, device in
                // Mole writes "N/A" or nothing when a device has no reading.
                DetailRow(name: device.name, value: device.battery.flatMap { $0.contains("%") ? $0 : nil } ?? "–")
            }
        }
    }
}

func watts(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...(value < 10 ? 1 : 0)))) + " W" }

func duration(_ minutes: Int) -> String {
    minutes < 60 ? String(localized: "\(minutes) min") : String(localized: "\(minutes / 60) hr \(minutes % 60) min")
}

private extension BatteryCondition {
    var text: String {
        switch self {
        case .normal: String(localized: "Normal")
        case .serviceRecommended: String(localized: "Service recommended")
        }
    }
}
