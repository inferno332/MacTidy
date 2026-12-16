// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct CoreBars: View {
    let cores: [DetailMetrics.Core]
    /// Of the tallest bar.
    var height: CGFloat = 34

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            // Fast cores first, as the two kinds have their own colour.
            ForEach(Array((cores.filter { !$0.isEfficiency } + cores.filter(\.isEfficiency)).enumerated()), id: \.offset) { _, core in
                RoundedRectangle(cornerRadius: 3)
                    .fill((core.isEfficiency ? Color.teal : .blue).gradient)
                    .frame(height: max(height * core.load / 100, 3))
                    .frame(maxWidth: .infinity)
                    .help(name(of: core, hasKinds: cores.contains(where: \.isEfficiency)))
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func name(of core: DetailMetrics.Core, hasKinds: Bool) -> String {
        let load = Int(core.load.rounded())
        // Intel Macs have one kind of core.
        guard hasKinds else { return String(localized: "Core: \(load)%") }
        return core.isEfficiency ? String(localized: "Efficiency core: \(load)%") : String(localized: "Performance core: \(load)%")
    }
}

struct FillBar: View {
    /// From 0 to 1.
    let value: Double
    let color: Color
    var height: CGFloat = 10

    var body: some View {
        Capsule().fill(.primary.opacity(0.08))
            .overlay(alignment: .leading) {
                GeometryReader { Capsule().fill(color.gradient).frame(width: $0.size.width * min(max(value, 0), 1)) }
            }
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
