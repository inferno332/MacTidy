// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Picks what the menu bar item shows and in which order.
struct MenuBarSettings: View {
    @State private var layout = MenuBarLayout.load()

    var body: some View {
        Section {
            Toggle("Show the icon", isOn: $layout.showsIcon).disabled(layout.metrics.isEmpty)
            Toggle("Name each value", isOn: $layout.showsLabels)
            Toggle("Show a cup while Keep Mac Awake is on", isOn: $layout.showsAwake)
            ForEach(Array(layout.metrics.enumerated()), id: \.element) { index, metric in
                LabeledContent {
                    HStack(spacing: 2) {
                        SmallRowButton("Move Up", symbol: "chevron.up", row: metric.title) { layout.metrics.swapAt(index, index - 1) }
                            .disabled(index == 0)
                        SmallRowButton("Move Down", symbol: "chevron.down", row: metric.title) { layout.metrics.swapAt(index, index + 1) }
                            .disabled(index == layout.metrics.count - 1)
                        SmallRowButton("Remove", symbol: "minus.circle", row: metric.title) { layout.metrics.remove(at: index) }
                    }
                } label: { Text(metric.title) }
            }
            Menu("Add a Value") {
                ForEach(MenuBarMetric.allCases.filter { !layout.metrics.contains($0) }) { metric in
                    Button { layout.metrics.append(metric) } label: { Text(metric.title) }
                }
            }
            .disabled(layout.metrics.count >= MenuBarLayout.maxMetrics)
        } header: {
            Text("Menu Bar Values")
        } footer: {
            Text("Up to four values appear next to the icon.")
        }
        .onChange(of: layout) { layout.save() }
    }
}
