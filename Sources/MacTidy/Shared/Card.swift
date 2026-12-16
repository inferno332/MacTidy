// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

extension View {
    func cardBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.primary.opacity(0.05), in: .rect(cornerRadius: 10))
    }
}
