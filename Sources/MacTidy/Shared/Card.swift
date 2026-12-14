// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

extension View {
    func card() -> some View { padding(16).cardBackground() }

    func cardBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.primary.opacity(0.045), in: .rect(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.07))
            }
    }
}

/// The page's colour, washed over the whole window.
struct PageBackground: View {
    let color: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let strength = scheme == .dark ? 0.24 : 0.16
        LinearGradient(colors: [color.opacity(strength), color.opacity(strength * 0.35)], startPoint: .top, endPoint: .bottom)
            .background(Color(nsColor: .windowBackgroundColor))
            .ignoresSafeArea()
    }
}
