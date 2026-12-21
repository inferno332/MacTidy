// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

struct ErrorBanner: View {
    let message: String
    var showsFrame: Bool = true
    var body: some View {
        // Roly worries inside a stamped flat Editorial Ledger notice with a terracotta edge bar.
        let content = HStack(spacing: 12) {
            Rectangle()
                .fill(Color(red: 0.816, green: 0.396, blue: 0.306))
                .frame(width: 3, height: 32)
            RolyView(.worried, animates: false).frame(width: 50, height: 37)
            Text(message).textSelection(.enabled)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)

        if showsFrame {
            content.paperSheet()
        } else {
            content
        }
    }
}
