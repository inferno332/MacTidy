// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A short fact about a group or a row.
struct CleanBadge: View {
    let title: LocalizedStringKey
    let symbol: String
    var isWarning = false

    var body: some View {
        // Not a Label: list rows tint its icon with the accent colour.
        HStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(isWarning ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .accessibilityHidden(true)
            Text(title).foregroundStyle(.secondary)
        }
        .font(.caption)
    }
}
