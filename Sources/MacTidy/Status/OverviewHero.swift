// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt
import TidyCore

/// The top of the Overview: Roly in the state that matches the Mac, and one sentence saying it.
/// The readings stay in the tiles below; the art never carries a number.
struct OverviewHero: View {
    @Environment(LiveModel.self) private var live
    let status: SystemStatus?
    let isChecking: Bool
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let advice = live.advice(batteryCapacity: status?.batteries?.first?.capacity,
                                 brokenStartupItems: brokenStartupItems, newStartupItems: newStartupItems)
        HStack(alignment: .center, spacing: 18) {
            RolyView(pose(advice)).frame(width: 176, height: 129)
            VStack(alignment: .leading, spacing: 6) {
                Text(headline(advice))
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .lineLimit(2)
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
                .controlSize(.large)
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .animation(Motion.settle, value: advice)
    }

    private func pose(_ advice: [HealthAdvice]) -> RolyPose {
        if advice.contains(where: Self.isSerious) { return .worried }
        if !advice.isEmpty { return .discovering }
        return isChecking && live.metrics == nil ? .working : .idle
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
