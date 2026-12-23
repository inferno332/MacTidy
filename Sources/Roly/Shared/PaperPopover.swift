// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

extension View {
    /// For the content of a popover: a sheet of the window's paper in place of the see-through system
    /// material, so the text keeps its contrast whatever is behind.
    func paperPopover() -> some View { modifier(PaperPopover()) }
}

private struct PaperPopover: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            // Secondary text becomes a lighter ink instead of the system's gray.
            .foregroundStyle(Surface.ink(scheme))
            .background {
                // A tone above the page it lies on, and larger than the content, so the arrow is the same paper.
                CottonPaperFill()
                    .overlay(.white.opacity(scheme == .dark ? 0.06 : 0.5))
                    .padding(-40)
            }
    }
}
