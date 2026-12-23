// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// An icon button in a settings row. The whole square takes the click, and VoiceOver
/// says which row it belongs to, since every row has the same buttons.
struct SmallRowButton: View {
    let title: LocalizedStringKey
    let symbol: String
    let row: Text
    let action: () -> Void

    init(_ title: LocalizedStringKey, symbol: String, row: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(title, symbol: symbol, row: Text(row), action: action)
    }

    init(_ title: LocalizedStringKey, symbol: String, row: Text, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.row = row
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 22, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help(Text(title))
        .accessibilityLabel(row + Text(verbatim: ", ") + Text(title))
    }
}
