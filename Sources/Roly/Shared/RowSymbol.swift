// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The symbol in front of a group, a tool or a task.
/// Styled in cohesive Editorial Broadsheet ink instead of clashing rainbow pastels.
struct RowSymbol: View {
    /// The symbol's width plus the usual 12 pt gap, for content set in line with the title.
    static let indent: CGFloat = 34
    let name: String
    let color: Color
    var useTintColor: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(useTintColor ? color : Surface.ink(scheme).opacity(0.76))
            .frame(width: 22)
            .accessibilityHidden(true)
    }
}
