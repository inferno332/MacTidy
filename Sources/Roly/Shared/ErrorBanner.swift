// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

struct ErrorBanner: View {
    let message: String
    var showsFrame: Bool = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        let content = HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(Surface.warn(scheme))
                .frame(width: 3, height: 24)
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Surface.warn(scheme))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Surface.ink(scheme))
                .textSelection(.enabled)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)

        if showsFrame {
            content
                .background {
                    ZStack {
                        shape.fill(Surface.rim(scheme)).offset(y: 1)
                        shape.fill(Surface.card(scheme))
                    }
                }
                .overlay { shape.strokeBorder(Surface.edge(scheme), lineWidth: 1) }
        } else {
            content
        }
    }
}
