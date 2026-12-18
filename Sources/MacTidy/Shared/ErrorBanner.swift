// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt

struct ErrorBanner: View {
    let message: String
    var body: some View {
        // Roly worries next to it; the text stays plain so it reads in both appearances.
        HStack(spacing: 10) {
            RolyView(.worried, animates: false).frame(width: 50, height: 37)
            Text(message).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
