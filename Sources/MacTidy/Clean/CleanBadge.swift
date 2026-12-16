// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A short fact about a group or a row.
struct CleanBadge: View {
    let title: LocalizedStringKey
    let symbol: String
    let color: Color

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(.primary)
            .symbolRenderingMode(.monochrome)
            .labelStyle(BadgeLabelStyle())
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(color.opacity(0.18), in: .capsule)
    }
}

/// List rows tint label icons with the accent colour; a badge keeps its text colour.
private struct BadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(.primary)
            configuration.title
        }
    }
}
