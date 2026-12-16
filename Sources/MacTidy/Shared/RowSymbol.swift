// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The symbol in front of a group, a tool or a task.
struct RowSymbol: View {
    let name: String
    let color: Color

    var body: some View {
        Image(systemName: name).font(.title2).foregroundStyle(color)
            .frame(width: 30)
            .accessibilityHidden(true)
    }
}
