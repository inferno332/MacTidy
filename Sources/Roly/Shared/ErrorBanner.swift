// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

struct ErrorBanner: View {
    let message: String
    var showsFrame: Bool = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // Roly worries inside a sharp 0 pt Editorial Ledger notice with a terracotta edge bar.
        let content = HStack(spacing: 12) {
            Rectangle()
                .fill(Surface.warn(scheme))
                .frame(width: 3, height: 32)
            RolyView(.worried, animates: false).frame(width: 50, height: 37)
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
                .background(Surface.card(scheme))
                .overlay { Rectangle().strokeBorder(Surface.edge(scheme), lineWidth: 1) }
        } else {
            content
        }
    }
}
