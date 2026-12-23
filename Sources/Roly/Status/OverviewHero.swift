// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Left-sheet editorial lead for `StatusView`: calm Swiss display typography printed directly
/// on the cold-press cotton / Charcoal Rag sheet while Roly's full-height torn studio sits beside it.
struct OverviewHero: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let advice = live.advice(
            batteryCapacity: status?.batteries?.first?.capacity,
            brokenStartupItems: brokenStartupItems,
            newStartupItems: newStartupItems
        )
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let ok = Surface.ok(scheme)
        let hasIssue = !advice.isEmpty

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(hasIssue ? warn : ok)
                    .frame(width: 7.5, height: 7.5)
                Text(kicker(advice))
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(hasIssue ? warn : muted)
            }

            Text(headline(advice))
                .font(.system(size: 34, weight: .heavy))
                .tracking(-1.0)
                .lineSpacing(-2)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)

            if advice.count > 1 {
                FlowLayout(spacing: 8) {
                    ForEach(Array(advice.enumerated()), id: \.offset) { _, item in
                        adviceChip(item)
                    }
                }
                .padding(.top, 10)
            } else {
                Text(detail(advice))
                    .font(.system(size: 13.5))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }

            HStack(spacing: 10) {
                if let first = advice.first, let page = first.page, page != .status {
                    Button(String(localized: "Open \(page.title) →")) { open(page) }
                        .ledgerPrimaryButton()
                    Button("Find Clutter") { open(.clean) }
                        .ledgerButton(compact: false)
                } else if hasIssue {
                    // Nothing in Roly fixes this, so no button may look like the answer.
                    Button("Find Clutter") { open(.clean) }
                        .ledgerButton(compact: false)
                    Button(Page.processes.title) { open(.processes) }
                        .ledgerButton(compact: false)
                } else {
                    Button(String(localized: "Find Clutter →")) { open(.clean) }
                        .ledgerPrimaryButton()
                    Button(Page.processes.title) { open(.processes) }
                        .ledgerButton(compact: false)
                }
            }
            .padding(.top, 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .animation(Motion.settle, value: advice)
    }

    private func kicker(_ advice: [HealthAdvice]) -> String {
        if live.metrics == nil { return "\(String(localized: "CHECKING")) · \(Self.chip.uppercased())" }
        let tag = switch strain(advice) {
        case .memory: String(localized: "MEMORY TIGHT")
        case .heat: String(localized: "RUNNING HOT")
        case .disk: String(localized: "DISK ALMOST FULL")
        case .none: advice.isEmpty ? String(localized: "ALL CLEAR") : String(localized: "CHECK")
        }
        return "\(tag) · \(Self.chip.uppercased())"
    }

    private enum Strain { case none, heat, memory, disk }

    private func strain(_ advice: [HealthAdvice]) -> Strain {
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

    @ViewBuilder private func adviceChip(_ item: HealthAdvice) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let serious = Self.isSerious(item)
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)

        let label = HStack(spacing: 6) {
            Circle()
                .fill(serious ? warn : muted)
                .frame(width: 5.5, height: 5.5)
            Text(item.title)
                .font(.system(size: 12, weight: item.page != nil ? .semibold : .medium))
                .foregroundStyle(item.page != nil ? ink : muted)
                .lineLimit(1)
            if item.page != nil {
                Text(verbatim: "→")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(muted)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Surface.card(scheme), in: shape)
        .overlay {
            shape.strokeBorder(
                serious ? warn.opacity(0.55) : Surface.strongEdge(scheme).opacity(0.38),
                lineWidth: 1
            )
        }

        if let page = item.page {
            Button { open(page) } label: { label }
                .buttonStyle(FocusablePlainButtonStyle())
                .help(item.message)
        } else {
            label.help(item.message)
        }
    }

    private func detail(_ advice: [HealthAdvice]) -> String {
        if let first = advice.first { return "\(first.title). \(first.message)" }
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

    private static let chip: String = {
        var text = [CChar](repeating: 0, count: 128), size = 128
        guard sysctlbyname("machdep.cpu.brand_string", &text, &size, nil, 0) == 0 else { return "Mac" }
        return ChipName.short(String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }()
}
