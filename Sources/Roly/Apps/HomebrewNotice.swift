// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Homebrew does not notice when an app it installed is moved to the Trash.
struct HomebrewNotice: View {
    let command: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Label("Homebrew still lists what you uninstalled", systemImage: "shippingbox")
                Text("To remove the entry, run this in Terminal: \(command)").font(.callout).textSelection(.enabled)
                Text("Homebrew may delete more files of the app, permanently. Skip this if you might restore the app.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            CopyCommandButton(command: command)
        }
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }
}
