// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// A bar with the share of the scan that is done, and the percentage beside it.
struct ScanProgressBar: View {
    let progress: ScanProgress
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 8) {
            ProgressView(value: progress.fraction)
                .tint(Page.clean.accent(scheme))
                .animation(.easeOut(duration: 0.4), value: progress.fraction)
            Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                .monospacedDigit()
                .foregroundStyle(Surface.muted(scheme))
                .frame(minWidth: 36, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Scan progress"))
        .accessibilityValue(Text(progress.fraction, format: .percent.precision(.fractionLength(0))))
    }
}
