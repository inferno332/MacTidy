// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// One reason why the Mac needs a look, and where to act on it.
struct AdviceRow: View {
    let item: HealthAdvice
    let open: (Page) -> Void

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).fontWeight(.medium)
                Text(item.message).font(.callout).foregroundStyle(.secondary)
                if let page = item.page {
                    Button("Open \(page.title)") { open(page) }.buttonStyle(.link).font(.callout)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
