// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// One tool, as a row of the form on the Tools page.
struct ToolCard<Control: View, Content: View>: View {
    let title: String
    let note: String
    let symbol: String
    let color: Color
    @ViewBuilder let control: Control
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RowSymbol(name: symbol, color: color)
                VStack(alignment: .leading) {
                    Text(title).font(.headline)
                    Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                control
            }
            // In line with the title.
            content.padding(.leading, RowSymbol.indent)
        }
        .padding(.vertical, 4)
    }
}

extension ToolCard where Content == EmptyView {
    init(title: String, note: String, symbol: String, color: Color, @ViewBuilder control: () -> Control) {
        self.init(title: title, note: note, symbol: symbol, color: color, control: control) { EmptyView() }
    }
}
