// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct ErrorBanner: View {
    let message: String
    var body: some View {
        // Only the symbol is tinted: orange text is too faint in light mode.
        Label {
            Text(message).textSelection(.enabled)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
