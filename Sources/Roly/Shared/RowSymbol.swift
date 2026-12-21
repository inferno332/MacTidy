// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Warm tinted 5 pt rounded icon badge for groups, tools, and tasks.
struct RowSymbol: View {
    /// The badge's width plus the usual 12 pt gap, for content set in line with the title.
    static let indent: CGFloat = 38
    let name: String
    let color: Color
    var useTintColor: Bool = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        let tint = useTintColor ? color : Surface.ink(scheme)

        Image(systemName: name)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(useTintColor ? color : Surface.ink(scheme).opacity(0.78))
            .frame(width: 26, height: 26)
            .background(Surface.tintWash(tint, scheme), in: shape)
            .overlay {
                shape.strokeBorder(tint.opacity(scheme == .dark ? 0.34 : 0.28), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}
