// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct RingGauge<Center: View>: View {
    /// From 0 to 1.
    let value: Double
    let color: Color
    var lineWidth: CGFloat = 7
    /// Leave off for values that change every few seconds: each animation costs CPU time.
    var isAnimated = false
    @ViewBuilder let center: Center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = min(max(value, 0), 1)
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle().trim(from: 0, to: shown)
                .stroke(color.gradient, style: .init(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion || !isAnimated ? nil : .smooth, value: shown)
            center
        }
        .padding(lineWidth / 2)
    }
}
