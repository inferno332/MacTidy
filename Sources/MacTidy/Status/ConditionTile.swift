// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The verdict. A click lists every reason and what to do about it.
struct ConditionTile: View {
    let uptime: TimeInterval?
    let advice: [HealthAdvice]
    let open: (Page) -> Void

    var body: some View {
        TileButton(title: headline) {
            tile
        } details: {
            if advice.isEmpty { Text("Nothing needs your attention.").foregroundStyle(.secondary) }
            ForEach(advice, id: \.self) { AdviceRow(item: $0, open: open) }
        }
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label {
                Text("Condition").foregroundStyle(.secondary)
            } icon: {
                Image(systemName: advice.isEmpty ? "checkmark.circle" : "exclamationmark.triangle.fill")
                    .foregroundStyle(advice.isEmpty ? Color.softGreen : .orange)
            }
            .font(.callout).frame(height: 20)
            Text(headline).font(.system(size: 24, weight: .semibold)).fontDesign(.rounded).minimumScaleFactor(0.7).padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(advice.prefix(2), id: \.self) { Text($0.title).help($0.message) }
                if advice.count > 2 { Text("and \(advice.count - 2) more").foregroundStyle(.secondary) }
            }
            .padding(.top, 4)
            Spacer(minLength: 4)
            Text(footnote).font(.callout).foregroundStyle(.secondary)
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .padding(13)
        .frame(height: TileMetrics.height)
        .cardBackground(accent: advice.isEmpty ? nil : Color(red: 0.83, green: 0.42, blue: 0.28))
    }

    private var headline: String {
        if uptime == nil { return String(localized: "Checking…") }
        return advice.isEmpty ? String(localized: "Running well") : String(localized: "Take a look")
    }

    private var footnote: String {
        guard let uptime else { return Self.chip }
        let hours = Int(uptime / 3600)
        return Self.chip + " · " + (hours >= 48 ? String(localized: "up \(hours / 24) d \(hours % 24) hr") : String(localized: "up \(hours) hr"))
    }

    private static let chip: String = {
        var text = [CChar](repeating: 0, count: 128), size = 128
        guard sysctlbyname("machdep.cpu.brand_string", &text, &size, nil, 0) == 0 else { return "Mac" }
        return ChipName.short(String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }()
}
