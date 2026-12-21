// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Editorial Ledger (Direction 1) 5-column ruled strip replacing the old 8 rounded boxes.
/// Every cell opens the exact same interactive detail popover when clicked.
struct OverviewTiles: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let metrics = live.metrics, details = live.details
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        HStack(spacing: 0) {
            cpuCell(metrics?.cpuPercent, details)
            divider(rule)
            gpuCell(metrics?.gpuPercent, details?.gpuTemperature)
            divider(rule)
            memoryCell(details?.memory)
            divider(rule)
            diskCell(metrics?.disk, details?.disk)
            divider(rule)
            fanCell(details)
        }
        .frame(height: 122)
        .overlay(alignment: .bottom) {
            Rectangle().fill(strongRule).frame(height: 1.5)
        }
    }

    private func divider(_ color: Color) -> some View {
        Rectangle().fill(color).frame(width: 1)
    }

    private static let gpuCores = LiveSampler.gpuCoreCount()
    private func percent(_ value: Double?) -> String { value.map { "\(Int($0.rounded()))" } ?? "–" }
    private func tempText(_ value: Double?) -> String? { value.map { "\(Temperature.degrees($0))\(Temperature.unit)" } }

    private func cpuCell(_ load: Double?, _ details: DetailMetrics?) -> some View {
        let isWarn = (details?.cpuTemperature ?? 0) >= 95
        return TileButton(title: "CPU") {
            LedgerCell(
                label: "CPU",
                tag: tempText(details?.cpuTemperature),
                tagIsWarning: isWarn,
                value: percent(load),
                unit: "%",
                footnote: details?.load.map { "\(ProcessInfo.processInfo.processorCount) cores · load \($0.formatted(.number.precision(.fractionLength(1))))" }
                    ?? "\(ProcessInfo.processInfo.processorCount) cores",
                barFraction: (load ?? 0) / 100,
                meterColor: .softBlue,
                coreLoads: details?.cores.map(\.load)
            )
        } details: {
            CPUDetails(details: details)
        }
    }

    private func gpuCell(_ load: Double?, _ temperature: Double?) -> some View {
        let isWarn = (temperature ?? 0) >= 95
        return TileButton(title: "GPU") {
            LedgerCell(
                label: "GPU",
                tag: tempText(temperature),
                tagIsWarning: isWarn,
                value: percent(load),
                unit: "%",
                footnote: Self.gpuCores.map { String(localized: "\($0)-core GPU") } ?? String(localized: "Graphics"),
                barFraction: (load ?? 0) / 100,
                meterColor: .softViolet,
                series: live.history[.gpu]
            )
        } details: {
            GPUDetails(load: load, temperature: temperature, cores: Self.gpuCores)
        }
    }

    private func memoryCell(_ memory: DetailMetrics.Memory?) -> some View {
        let isTight = memory.map { $0.pressure != .normal } ?? false
        let pct = memory.map { Double($0.used) / Double($0.total) * 100 }
        let tag: String? = memory.map {
            $0.pressure == .critical ? String(localized: "OVERLOADED") : isTight ? String(localized: "TIGHT") : String(localized: "NORMAL")
        }
        return TileButton(title: String(localized: "Memory")) {
            LedgerCell(
                label: String(localized: "Memory"),
                tag: tag,
                tagIsWarning: isTight,
                value: percent(pct),
                unit: "%",
                footnote: memory.map { "\(memoryBytes($0.used)) · swap \(memoryBytes($0.swapUsed))" } ?? " ",
                barFraction: (pct ?? 0) / 100,
                meterColor: .softRose,
                isWarning: isTight
            )
        } details: {
            if let memory { MemoryDetails(memory: memory) }
        }
    }

    private func diskCell(_ disk: LiveMetrics.Usage?, _ activity: DetailMetrics.DiskActivity?) -> some View {
        let used = shortBytes(Double(disk?.used ?? 0)), free = shortBytes(Double(disk?.free ?? 0))
        let isWarn = (disk?.percent ?? 0) >= 90
        return TileButton(title: String(localized: "Disk")) {
            LedgerCell(
                label: String(localized: "Disk"),
                tag: String(localized: "\(free.number) \(free.unit) free"),
                tagIsWarning: isWarn,
                value: used.number,
                unit: String(localized: "\(used.unit) used"),
                footnote: activity.map { "R \(shortRate($0.read)) · W \(shortRate($0.written))" } ?? " ",
                barFraction: (disk?.percent ?? 0) / 100,
                meterColor: .softTeal,
                isWarning: isWarn
            )
        } details: {
            if let disk { StorageDetails(disk: disk) }
        }
    }

    private func fanCell(_ details: DetailMetrics?) -> some View {
        let state = ProcessInfo.processInfo.thermalState
        let fan = details?.fans.max()
        let heat = details?.cpuTemperature
        let isWarn = state != .nominal
        let tag = state == .nominal ? String(localized: "COOL") : state == .fair ? String(localized: "WARM") : String(localized: "HOT")
        return TileButton(title: String(localized: "Cooling")) {
            LedgerCell(
                label: fan == nil ? String(localized: "Temperature") : String(localized: "Fan"),
                tag: tag,
                tagIsWarning: isWarn,
                value: (fan.map { Int($0.rounded()) } ?? heat.map { Temperature.degrees($0) })?.formatted() ?? "–",
                unit: fan == nil ? Temperature.unit : String(localized: "RPM"),
                footnote: fan == 0 ? String(localized: "Fan is resting") : String(localized: "Managed by macOS"),
                barFraction: fan.map { $0 <= 0 ? 0 : min(max($0 / 6000.0, 0.08), 1.0) } ?? ((heat ?? 0) / 105.0),
                meterColor: .softGreen,
                isWarning: isWarn,
                series: fan == nil ? live.history[.heat] : nil
            )
        } details: {
            CoolingDetails(details: details, cpuPeak: live.cpuHeatPeak)
        }
    }
}

private struct LedgerCell: View {
    let label: String
    let tag: String?
    let tagIsWarning: Bool
    let value: String
    let unit: String
    let footnote: String
    let barFraction: Double
    var meterColor: Color = .brand
    var isWarning: Bool = false
    var coreLoads: [Double]? = nil
    var series: [Double]? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)
        let activeMeter = isWarning ? warn : meterColor
        let badgeShape = RoundedRectangle(cornerRadius: Radius.badge, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(activeMeter)
                    .frame(width: 6, height: 6)
                Text(label.uppercased())
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(muted)
                Spacer(minLength: 4)
                if let tag {
                    if tagIsWarning {
                        Text(tag)
                            .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                            .tracking(0.4)
                            .foregroundStyle(warnFg)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 2)
                            .background(warn, in: badgeShape)
                    } else {
                        Text(tag)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(muted)
                    }
                }
            }
            .frame(height: 18)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 31, weight: .heavy))
                    .tracking(-0.8)
                    .monospacedDigit()
                    .foregroundStyle(isWarning ? warn : ink)
                Text(unit)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(muted)
                Spacer(minLength: 0)
            }
            .padding(.top, 8)

            Spacer(minLength: 6)

            // Crisp color-coded tactile analog instrument meter (zero blur or glow).
            meterView(color: activeMeter, rule: rule)
                .frame(height: 13, alignment: .bottom)

            Text(footnote)
                .font(.system(size: 11, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 7)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func meterView(color: Color, rule: Color) -> some View {
        let barShape = RoundedRectangle(cornerRadius: 1.5, style: .continuous)
        if let coreLoads, !coreLoads.isEmpty {
            HStack(alignment: .bottom, spacing: coreLoads.count > 12 ? 2 : 3) {
                ForEach(Array(coreLoads.enumerated()), id: \.offset) { _, load in
                    let pct = max(0.16, min(1.0, load / 100.0))
                    barShape
                        .fill(load >= 15 ? color : rule)
                        .frame(height: 13 * pct)
                        .frame(maxWidth: .infinity)
                }
            }
        } else if let series, series.count >= 4 {
            let slice = Array(series.suffix(10))
            let top = max(slice.max() ?? 100, 20)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(slice.enumerated()), id: \.offset) { _, v in
                    let pct = max(0.16, min(1.0, v / top))
                    barShape
                        .fill(color)
                        .frame(height: 13 * pct)
                        .frame(maxWidth: .infinity)
                }
            }
        } else {
            let total = 10
            let lit = max(0, min(total, Int((barFraction * Double(total)).rounded())))
            HStack(spacing: 3) {
                ForEach(0..<total, id: \.self) { idx in
                    barShape
                        .fill(idx < lit ? color : rule)
                        .frame(height: 10)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
