// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics

/// Where the menu bar panel goes: under its item, and never past the screen's edge.
public enum PanelPlacement {
    private static let gap: CGFloat = 6, margin: CGFloat = 8

    public static func origin(of size: CGSize, below item: CGRect, on screen: CGRect) -> CGPoint {
        let right = screen.maxX - size.width - margin
        return CGPoint(x: max(min(item.minX, right), screen.minX + margin), y: item.minY - gap - size.height)
    }
}
