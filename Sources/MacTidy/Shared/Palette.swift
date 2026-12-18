// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Five quiet tones of equal weight for symbols, charts and the disk map. They tell things
/// apart and never fill a page. Orange is not one of them: it means that something needs attention.
extension Color {
    static let softBlue = soft(light: (0.22, 0.45, 0.76), dark: (0.47, 0.67, 0.93))
    static let softTeal = soft(light: (0.08, 0.50, 0.51), dark: (0.40, 0.76, 0.74))
    static let softViolet = soft(light: (0.46, 0.37, 0.76), dark: (0.70, 0.62, 0.93))
    static let softRose = soft(light: (0.77, 0.32, 0.44), dark: (0.92, 0.57, 0.66))
    static let softGreen = soft(light: (0.21, 0.53, 0.29), dark: (0.52, 0.78, 0.54))

    /// MacTidy's accent: the moss on the garden stones, for the main buttons, switches and progress.
    /// Deeper in light mode so white text on it stays readable.
    static let brand = soft(light: (0.30, 0.44, 0.26), dark: (0.52, 0.68, 0.44))

    private typealias Parts = (red: Double, green: Double, blue: Double)

    private static func soft(light: Parts, dark: Parts) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let parts = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: parts.red, green: parts.green, blue: parts.blue, alpha: 1)
        })
    }
}
