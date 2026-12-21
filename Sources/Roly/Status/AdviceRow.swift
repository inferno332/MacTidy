// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// One reason why the Mac needs a look, and where to act on it.
struct AdviceRow: View {
    let item: HealthAdvice
    let open: (Page) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).fontWeight(.medium).foregroundStyle(Surface.ink(scheme))
                Text(item.message).font(.callout).foregroundStyle(Surface.muted(scheme))
                if let page = item.page {
                    Button("Open \(page.title)") { open(page) }
                        .buttonStyle(.link)
                        .foregroundStyle(page.accent(scheme))
                        .font(.callout)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Surface.warn(scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
