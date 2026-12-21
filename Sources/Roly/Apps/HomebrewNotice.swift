// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Homebrew does not notice when an app it installed is moved to the Trash.
struct HomebrewNotice: View {
    let command: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Label("Homebrew still lists what you uninstalled", systemImage: "shippingbox")
                    .foregroundStyle(Surface.ink(scheme))
                Text("To remove the entry, run this in Terminal: \(command)")
                    .font(.callout)
                    .foregroundStyle(Surface.ink(scheme))
                    .textSelection(.enabled)
                Text("Homebrew may delete more files of the app, permanently. Skip this if you might restore the app.")
                    .font(.callout)
                    .foregroundStyle(Surface.muted(scheme))
            }
            Spacer()
            CopyCommandButton(command: command)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .paperSheet(accent: Surface.warn(scheme))
    }
}
