// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Swiss hairline metric grid printed directly onto the cotton / Charcoal Rag sheet (zero floating
/// rounded boxes). Every cell still opens its full interactive detail popover on click.
struct OverviewTiles: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    /// What the map beside the readings shows. A click on a reading changes it.
    @Binding var subject: MapSubject
    let open: (Page) -> Void

    var body: some View {
        let metrics = live.metrics, details = live.details
        let rule = Surface.hairline(scheme)

        VStack(spacing: 0) {
            Rectangle().fill(rule).frame(height: 1)

            // Spacious 4-column single-row KPI strip on wide Overview sheets, falling back to 2×2 on narrow windows.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    cpuCell(metrics?.cpuPercent, details, compactLayout: true)
                        .frame(maxWidth: .infinity)
                    Rectangle().fill(rule).frame(width: 1)
                    memoryCell(details?.memory, compactLayout: true)
                        .frame(maxWidth: .infinity)
                    Rectangle().fill(rule).frame(width: 1)
                    diskCell(metrics?.disk, details?.disk, compactLayout: true)
                        .frame(maxWidth: .infinity)
                    Rectangle().fill(rule).frame(width: 1)
                    fanCell(details, compactLayout: true)
                        .frame(maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 570)

                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        cpuCell(metrics?.cpuPercent, details, compactLayout: false)
                            .frame(maxWidth: .infinity)
                        Rectangle().fill(rule).frame(width: 1)
                        memoryCell(details?.memory, compactLayout: false)
                            .frame(maxWidth: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    Rectangle().fill(rule).frame(height: 1)

                    HStack(spacing: 0) {
                        diskCell(metrics?.disk, details?.disk, compactLayout: false)
                            .frame(maxWidth: .infinity)
                        Rectangle().fill(rule).frame(width: 1)
                        fanCell(details, compactLayout: false)
                            .frame(maxWidth: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            Rectangle().fill(rule).frame(height: 1)

            // Compact single-line GPU bar below the KPI strip so all 5 detail popovers remain accessible
            gpuRow(metrics?.gpuPercent, details?.gpuTemperature)

            Rectangle().fill(rule).frame(height: 1)
        }
        .padding(.horizontal, 28)
    }

    private static let gpuCores = LiveSampler.gpuCoreCount()
    private func percent(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))" } ?? "–" }
    private func tempText(_ value: Double?) -> String? { value.map { "\(Temperature.degrees($0))\(Temperature.unit)" } }

    private func cpuCell(_ load: Double?, _ details: DetailMetrics?, compactLayout: Bool) -> some View {
        let isWarn = (details?.cpuTemperature ?? 0) >= 95
        return TileButton(title: "CPU", actionTitle: String(localized: "Open \(Page.processes.title) →"), action: { open(.processes) }, onOpen: { subject = .cpu }) {
            SheetMetricCell(
                isOnMap: subject == .cpu,
                label: "CPU",
                tag: tempText(details?.cpuTemperature),
                tagIsWarning: isWarn,
                value: percent(load),
                unit: "%",
                footnote: details?.load.map { String(localized: "\(ProcessInfo.processInfo.processorCount) cores · load \($0.formatted(.number.precision(.fractionLength(1))))") }
                    ?? String(localized: "\(ProcessInfo.processInfo.processorCount) cores"),
                isWarning: isWarn,
                isFourColumn: compactLayout,
                leadingPad: false,
                trailingPad: true
            )
        } details: {
            CPUDetails(details: details)
        }
    }

    private func memoryCell(_ memory: DetailMetrics.Memory?, compactLayout: Bool) -> some View {
        let isTight = memory.map { $0.pressure != .normal } ?? false
        let pct = memory.map { Double($0.used) / Double($0.total) * 100 }
        let tag: String? = memory.map {
            $0.pressure == .critical ? String(localized: "OVERLOADED") : isTight ? String(localized: "TIGHT") : String(localized: "NORMAL")
        }
        return TileButton(title: String(localized: "Memory"), actionTitle: String(localized: "Open \(Page.processes.title) →"), action: { open(.processes) }, onOpen: { subject = .memory }) {
            SheetMetricCell(
                isOnMap: subject == .memory,
                label: String(localized: "Memory"),
                tag: tag,
                tagIsWarning: isTight,
                value: percent(pct),
                unit: "%",
                footnote: memory.map { String(localized: "\(memoryBytes($0.used)) · swap \(memoryBytes($0.swapUsed))") } ?? " ",
                isWarning: isTight,
                isFourColumn: compactLayout,
                leadingPad: true,
                trailingPad: compactLayout
            )
        } details: {
            if let memory { MemoryDetails(memory: memory) }
        }
    }

    private func diskCell(_ disk: LiveMetrics.Usage?, _ activity: DetailMetrics.DiskActivity?, compactLayout: Bool) -> some View {
        let used = shortBytes(Double(disk?.used ?? 0)), free = shortBytes(Double(disk?.free ?? 0))
        let isWarn = (disk?.percent ?? 0) >= 90
        return TileButton(title: String(localized: "Disk"), actionTitle: String(localized: "Open \(Page.disk.title) →"), action: { open(.disk) }, onOpen: { subject = .disk }) {
            SheetMetricCell(
                isOnMap: subject == .disk,
                label: String(localized: "Disk"),
                tag: String(localized: "\(free.number) \(free.unit) free"),
                tagIsWarning: isWarn,
                value: used.number,
                unit: String(localized: "\(used.unit) used"),
                footnote: activity.map { String(localized: "R \(shortRate($0.read)) · W \(shortRate($0.written))") } ?? " ",
                isWarning: isWarn,
                isFourColumn: compactLayout,
                leadingPad: compactLayout,
                trailingPad: true
            )
        } details: {
            if let disk { StorageDetails(disk: disk) }
        }
    }

    private func fanCell(_ details: DetailMetrics?, compactLayout: Bool) -> some View {
        let state = ProcessInfo.processInfo.thermalState
        let fan = details?.fans.max()
        let heat = details?.cpuTemperature
        let isWarn = state != .nominal
        let tag = state == .nominal ? String(localized: "COOL") : state == .fair ? String(localized: "WARM") : String(localized: "HOT")
        return TileButton(title: String(localized: "Cooling")) {
            SheetMetricCell(
                label: fan == nil ? String(localized: "Temperature") : String(localized: "Fan"),
                tag: tag,
                tagIsWarning: isWarn,
                value: (fan.map { Int($0.rounded()) } ?? heat.map { Temperature.degrees($0) })?.formatted() ?? "–",
                unit: fan == nil ? Temperature.unit : String(localized: "RPM"),
                footnote: fan == 0 ? String(localized: "Fan is resting") : String(localized: "Managed by macOS"),
                isWarning: isWarn,
                isFourColumn: compactLayout,
                leadingPad: true,
                trailingPad: false
            )
        } details: {
            CoolingDetails(details: details, cpuPeak: live.cpuHeatPeak)
        }
    }

    private func gpuRow(_ load: Double?, _ temperature: Double?) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let coresText = Self.gpuCores.map { String(localized: "\($0) cores") } ?? String(localized: "Graphics")
        return TileButton(title: "GPU") {
            HStack(spacing: 8) {
                Text(verbatim: "GPU")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.7)
                    .foregroundStyle(muted)
                Text(coresText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(muted)
                Spacer(minLength: 8)
                if let t = tempText(temperature) {
                    Text(t)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                }
                Text(verbatim: "\(percent(load))%")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                    .padding(.trailing, 24)
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        } details: {
            GPUDetails(load: load, temperature: temperature, cores: Self.gpuCores)
        }
    }
}

private struct SheetMetricCell: View {
    var isOnMap = false
    @Environment(\.cottonStageAvailable) private var hasMap
    let label: String
    let tag: String?
    let tagIsWarning: Bool
    let value: String
    let unit: String
    let footnote: String
    var isWarning: Bool = false
    var isFourColumn: Bool = false
    var leadingPad: Bool = false
    var trailingPad: Bool = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Text(label.uppercased())
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.7)
                    .foregroundStyle(isWarning ? warn : muted)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let tag {
                    Text(tag)
                        .font(.system(size: 10, weight: tagIsWarning ? .bold : .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(tagIsWarning ? warn : muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: isFourColumn ? 24 : 27, weight: .heavy))
                    .tracking(-0.7)
                    .monospacedDigit()
                    .foregroundStyle(isWarning ? warn : ink)
                    .lineLimit(1)
                Text(unit)
                    .font(.system(size: isFourColumn ? 11 : 12, weight: .semibold))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Text(footnote)
                .font(.system(size: isFourColumn ? 11 : 11.5))
                .foregroundStyle(muted)
                .lineLimit(1)
                .minimumScaleFactor(0.80)
        }
        .padding(.vertical, 12)
        .padding(.leading, leadingPad ? (isFourColumn ? 14 : 16) : 2)
        .padding(.trailing, trailingPad ? (isFourColumn ? 14 : 16) : 2)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .top) { if isOnMap, hasMap { Rectangle().fill(ink).frame(height: 2) } }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}
