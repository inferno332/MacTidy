// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Five quiet archival tones of equal weight for symbols, charts and the disk map.
/// Calibrated to sit warmly on Editorial Ledger newsprint (#E8E1D3) and charcoal (#191816).
extension Color {
    static let softBlue = soft(light: (0.24, 0.36, 0.56), dark: (0.50, 0.64, 0.84))
    static let softTeal = soft(light: (0.16, 0.42, 0.39), dark: (0.45, 0.72, 0.66))
    static let softViolet = soft(light: (0.44, 0.34, 0.54), dark: (0.68, 0.58, 0.78))
    static let softRose = soft(light: (0.68, 0.28, 0.24), dark: (0.84, 0.46, 0.38))
    static let softGreen = soft(light: (0.20, 0.43, 0.31), dark: (0.48, 0.72, 0.59))

    /// MacTidy's accent: warm terracotta ink tied directly to Roly's nose and the Ledger stamp.
    static let brand = soft(light: (0.72, 0.26, 0.17), dark: (0.82, 0.40, 0.31))

    private typealias Parts = (red: Double, green: Double, blue: Double)

    private static func soft(light: Parts, dark: Parts) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let parts = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
        })
    }
}
