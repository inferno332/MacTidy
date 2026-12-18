// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// The look of MacTidy's big numbers: rounded, with digits that roll to a new value.
struct Figure: ViewModifier {
    let value: String
    let size: Font
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .font(size.weight(.semibold))
            .fontDesign(.rounded)
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .snappy, value: value)
    }
}

extension View {
    /// Styles a number that changes while the page is open. `value` is the shown text.
    func figure(_ value: String, size: Font = .title) -> some View {
        modifier(Figure(value: value, size: size))
    }
}
