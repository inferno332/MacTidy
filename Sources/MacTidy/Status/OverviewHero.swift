// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt
import TidyCore

/// The top of the Overview: the maintenance office. The Mac is a machine on the floor (its screen and
/// chimney follow the processor), memory a stack of crates and the disk a filing cabinet, all read live.
/// Roly reacts to whichever is under strain, and the sentence on the wall says what it adds up to.
struct OverviewHero: View {
    @Environment(LiveModel.self) private var live
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let advice = live.advice(batteryCapacity: status?.batteries?.first?.capacity,
                                 brokenStartupItems: brokenStartupItems, newStartupItems: newStartupItems)
        let metrics = live.metrics
        ZStack(alignment: .topLeading) {
            // Rounded, so the room redraws for a real change and not for every small flicker.
            OfficeScene(cpu: ((metrics?.cpuPercent ?? 0) / 10).rounded() * 10, memory: ((metrics?.memory?.percent ?? 0) / 5).rounded() * 5,
                        disk: (metrics?.disk?.percent ?? 0).rounded(),
                        labels: labels(metrics), health: health(advice), strain: strain(advice), reserve: 330)
            VStack(alignment: .leading, spacing: 6) {
                Text(headline(advice))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                Text(detail(advice)).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: 8) {
                    if let first = advice.first, let page = first.page, page != .status {
                        Button(String(localized: "Open \(page.title)")) { open(page) }.buttonStyle(.borderedProminent)
                        Button("Find Clutter") { open(.clean) }
                    } else {
                        Button("Find Clutter") { open(.clean) }.buttonStyle(.borderedProminent)
                    }
                }
                .padding(.top, 6)
            }
            .frame(width: 300, alignment: .leading)
            .padding(.leading, 22)
            .padding(.top, 24)
        }
        .frame(height: 220)
        .sceneSurface()
        .animation(Motion.settle, value: advice)
    }

    private func labels(_ metrics: LiveMetrics?) -> [(String, String)] {
        let percent = { (value: Double?) in value.map { "\(Int($0.rounded()))%" } ?? "–" }
        return [
            (String(localized: "CPU"), percent(metrics?.cpuPercent)),
            (String(localized: "Memory"), metrics?.memory.map { bytes($0.used) } ?? "–"),
            (String(localized: "Disk"), metrics?.disk.map { String(localized: "\(bytes($0.free)) free") } ?? "–"),
        ]
    }

    private func health(_ advice: [HealthAdvice]) -> OfficeScene.Health {
        if live.metrics == nil { return .unknown }
        if advice.contains(where: Self.isSerious) { return .serious }
        return advice.isEmpty ? .fine : .advice
    }

    /// The part of the Mac the room shows under strain: the first advice the room can draw.
    private func strain(_ advice: [HealthAdvice]) -> OfficeScene.Strain {
        for item in advice {
            switch item {
            case .overheating, .busyProcess: return .heat
            case .memoryPressure: return .memory
            case .diskAlmostFull: return .disk
            default: continue
            }
        }
        return .none
    }

    private func headline(_ advice: [HealthAdvice]) -> String {
        if live.metrics == nil { return String(localized: "Taking a look around…") }
        if advice.contains(where: Self.isSerious) { return String(localized: "Your Mac needs attention.") }
        switch advice.count {
        case 0: return String(localized: "Your Mac is in good shape.")
        case 1: return String(localized: "One thing could use a look.")
        default: return String(localized: "\(advice.count) things could use a look.")
        }
    }

    private func detail(_ advice: [HealthAdvice]) -> String {
        if let first = advice.first { return first.title }
        if live.metrics == nil { return String(localized: "Reading storage, memory, heat and battery.") }
        return String(localized: "Storage, memory, heat and battery are all fine right now.")
    }

    private static func isSerious(_ advice: HealthAdvice) -> Bool {
        switch advice {
        case .driveFailing: true
        case .overheating(let isCritical), .memoryPressure(let isCritical, _): isCritical
        default: false
        }
    }
}
