// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Editorial Ledger (Direction 1) top spread: raw paper ticket copy on the left, hand-torn
/// 16-bit workshop art seamlessly blended on the right, separated from the ledger below by
/// one crisp 1.5 pt rule. Zero rounded cards, drop shadows or glowing borders.
struct OverviewHero: View {
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let status: SystemStatus?
    let brokenStartupItems: Int
    let newStartupItems: Int
    let open: (Page) -> Void

    var body: some View {
        let advice = live.advice(batteryCapacity: status?.batteries?.first?.capacity,
                                 brokenStartupItems: brokenStartupItems, newStartupItems: newStartupItems)
        let metrics = live.metrics
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let ok = Surface.ok(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let hasIssue = !advice.isEmpty

        ZStack(alignment: .topLeading) {
            OfficeScene(
                cpu: ((metrics?.cpuPercent ?? 0) / 5).rounded() * 5,
                memory: ((metrics?.memory?.percent ?? 0) / 5).rounded() * 5,
                disk: (metrics?.disk?.percent ?? 0).rounded(),
                fanRpm: live.details?.fans.max() ?? 0,
                labels: labels(metrics),
                health: health(advice),
                strain: strain(advice),
                reserve: 460,
                paperOverride: paper
            ) { part in
                switch part {
                case .cpu, .memory:
                    open(.processes)
                case .disk:
                    open(.disk)
                case .roly:
                    if let first = advice.first, let page = first.page, page != .status {
                        open(page)
                    } else {
                        open(.clean)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Rectangle()
                        .fill(hasIssue ? warn : ok)
                        .frame(width: 7, height: 7)
                    Text(kicker(advice))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(muted)
                }

                Text(headline(advice))
                    .font(.system(size: 36, weight: .heavy))
                    .tracking(-1.0)
                    .lineSpacing(-3)
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .frame(maxWidth: 380, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)

                Text(detail(advice))
                    .font(.system(size: 13.5))
                    .foregroundStyle(muted)
                    .lineLimit(2)
                    .padding(.top, 10)

                HStack(spacing: 10) {
                    if let first = advice.first, let page = first.page, page != .status {
                        Button { open(page) } label: {
                            Text(String(localized: "Open \(page.title) →"))
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(paper)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 8)
                                .background(ink)
                        }
                        .buttonStyle(.plain)
                        Button { open(.clean) } label: {
                            Text("Find Clutter")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .overlay { Rectangle().strokeBorder(strongRule, lineWidth: 1.3) }
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button { open(.clean) } label: {
                            Text(String(localized: "Find Clutter →"))
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(paper)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 8)
                                .background(ink)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 20)

                Spacer(minLength: 10)

                // Dashed ticket metadata line
                HStack(spacing: 14) {
                    Text(verbatim: osText.uppercased())
                    if let uptime = live.details?.uptime {
                        Text(verbatim: uptimeText(uptime).uppercased())
                    }
                    if let battery = metrics?.battery {
                        let health = status?.batteries?.first?.capacity
                        if let health {
                            Text(verbatim: "BAT \(battery.percent)% · \(health)%")
                        } else {
                            Text(verbatim: "BAT \(battery.percent)%")
                        }
                    }
                }
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
                .padding(.top, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) {
                    Canvas { ctx, size in
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: 0.5))
                        p.addLine(to: CGPoint(x: size.width, y: 0.5))
                        ctx.stroke(p, with: .color(rule), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    .frame(height: 1)
                }
            }
            .frame(width: 440, alignment: .leading)
            .padding(.leading, 30)
            .padding(.top, 26)
            .padding(.bottom, 22)
            .animation(Motion.settle, value: advice)
        }
        .frame(height: 274)
        .overlay(alignment: .bottom) {
            Rectangle().fill(strongRule).frame(height: 1.5)
        }
    }

    private var osText: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion)"
    }

    private func uptimeText(_ uptime: TimeInterval) -> String {
        let hours = Int(uptime / 3600)
        return hours >= 48 ? "UP \(hours / 24)D \(hours % 24)H" : "UP \(hours)H"
    }

    private func kicker(_ advice: [HealthAdvice]) -> String {
        if live.metrics == nil { return "CHECKING · \(Self.chip.uppercased())" }
        let tag = switch strain(advice) {
        case .memory: "MEMORY TIGHT"
        case .heat: "THERMALS HIGH"
        case .disk: "DISK FULL"
        case .none: advice.isEmpty ? "ALL CLEAR" : "CHECK"
        }
        return "\(tag) · \(Self.chip.uppercased())"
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

    private static let chip: String = {
        var text = [CChar](repeating: 0, count: 128), size = 128
        guard sysctlbyname("machdep.cpu.brand_string", &text, &size, nil, 0) == 0 else { return "Mac" }
        return ChipName.short(String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }()
}
