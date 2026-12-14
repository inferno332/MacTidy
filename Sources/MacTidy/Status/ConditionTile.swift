// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The verdict and what to do about it. The rings show the three things that
/// fill up: processor, memory and disk.
struct ConditionTile: View {
    let uptime: TimeInterval?
    let advice: [HealthAdvice]
    let cpu: Double
    let memory: Double
    let disk: Double
    let open: (Page) -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: advice.isEmpty ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(advice.isEmpty ? .green : .orange).frame(width: 18)
                    Text("Condition").fontWeight(.semibold).foregroundStyle(.secondary)
                }
                .font(.callout).frame(height: 20)
                Text(headline).font(.system(size: 26, weight: .bold, design: .rounded)).padding(.top, 8)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(advice.prefix(2), id: \.self) { item in
                        if let page = item.page {
                            Button { open(page) } label: {
                                HStack(spacing: 3) {
                                    Text(item.title)
                                    Image(systemName: "chevron.forward").font(.caption2)
                                }
                            }
                            .buttonStyle(.plain)
                            .help("\(item.message) Click to open \(page.title).")
                        } else {
                            Text(item.title).help(item.message)
                        }
                    }
                }
                .padding(.top, 4)
                Spacer(minLength: 4)
                Text(footnote).font(.callout).foregroundStyle(.secondary)
            }
            .lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            ZStack {
                RingGauge(value: cpu / 100, color: .blue, lineWidth: 7) { EmptyView() }.frame(width: 84, height: 84)
                RingGauge(value: memory / 100, color: .orange, lineWidth: 7) { EmptyView() }.frame(width: 63, height: 63)
                RingGauge(value: disk / 100, color: .teal, lineWidth: 7) { EmptyView() }.frame(width: 42, height: 42)
            }
            .help("CPU \(Int(cpu))%, memory \(Int(memory))%, disk \(Int(disk))%")
            .accessibilityHidden(true)
        }
        .padding(14)
        .frame(height: 156)
        .cardBackground()
    }

    private var headline: String {
        if uptime == nil { return String(localized: "Checking…") }
        return advice.isEmpty ? String(localized: "Running well") : String(localized: "Take a look")
    }

    private var footnote: String {
        guard let uptime else { return Self.chip }
        let hours = Int(uptime / 3600)
        return Self.chip + " · " + (hours >= 24 ? String(localized: "up \(hours / 24) days") : String(localized: "up \(hours) hr"))
    }

    private static let chip: String = {
        var text = [CChar](repeating: 0, count: 128), size = 128
        guard sysctlbyname("machdep.cpu.brand_string", &text, &size, nil, 0) == 0 else { return "Mac" }
        return ChipName.short(String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }()
}
