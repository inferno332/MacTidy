// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Asks before Homebrew updates apps that are open, which closes them.
struct UpdateAllSheet: View {
    let count: Int
    let openApps: [AppUpdate]
    let start: (_ left: Set<AppUpdate.ID>) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var closing: Set<AppUpdate.ID>

    init(count: Int, openApps: [AppUpdate], start: @escaping (Set<AppUpdate.ID>) -> Void) {
        self.count = count
        self.openApps = openApps
        self.start = start
        _closing = State(initialValue: Set(openApps.map(\.id)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Update \(count) with Homebrew?").font(.headline)
            if openApps.isEmpty {
                Text("Apps that need an administrator password will report an error and be skipped.")
                    .foregroundStyle(.secondary)
            } else {
                Text("These apps are open. Updating asks them to quit, then opens them again. Apps you leave unchecked are not updated.")
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(openApps) { app in
                        Toggle("Quit \(app.name) and update", isOn: $closing[contains: app.id])
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Update") {
                    start(Set(openApps.map(\.id)).subtracting(closing))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
