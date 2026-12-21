// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// One tool, as an edge-to-edge editorial band on the Tools page.
struct ToolCard<Control: View, Content: View>: View {
    let title: String
    let note: String
    let symbol: String
    let color: Color
    @ViewBuilder let control: Control
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                RowSymbol(name: symbol, color: color)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Surface.ink(scheme))
                    Text(note)
                        .font(.system(size: 12))
                        .foregroundStyle(Surface.muted(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    control
                }
            }
            // In line with the title.
            content.padding(.leading, RowSymbol.indent)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension ToolCard where Content == EmptyView {
    init(title: String, note: String, symbol: String, color: Color, @ViewBuilder control: () -> Control) {
        self.init(title: title, note: note, symbol: symbol, color: color, control: control) { EmptyView() }
    }
}
