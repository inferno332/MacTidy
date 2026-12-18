// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The symbol in front of a group, a tool or a task.
struct RowSymbol: View {
    /// The symbol's width plus the usual 12 pt gap, for content set in line with the title.
    static let indent: CGFloat = 34
    let name: String
    let color: Color

    var body: some View {
        // System Settings size: one step above body text, not a title.
        Image(systemName: name).font(.title3).foregroundStyle(color)
            .frame(width: 22)
            .accessibilityHidden(true)
    }
}
