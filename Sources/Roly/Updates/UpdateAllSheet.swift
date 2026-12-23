// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Asks before Homebrew updates apps that are open, which closes them.
struct UpdateAllSheet: View {
    let count: Int
    let openApps: [AppUpdate]
    let start: (_ left: Set<AppUpdate.ID>) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var closing: Set<AppUpdate.ID>

    init(count: Int, openApps: [AppUpdate], start: @escaping (Set<AppUpdate.ID>) -> Void) {
        self.count = count
        self.openApps = openApps
        self.start = start
        _closing = State(initialValue: Set(openApps.map(\.id)))
    }

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        VStack(alignment: .leading, spacing: 16) {
            Text("Update \(count) with Homebrew?")
                .font(.headline)
                .foregroundStyle(ink)
            if openApps.isEmpty {
                Text("Apps that need an administrator password will ask for it in a macOS dialog.")
                    .foregroundStyle(muted)
            } else {
                Text("These apps are open. Updating asks them to quit, then opens them again. Apps you leave unchecked are not updated.")
                    .foregroundStyle(muted)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(openApps) { app in
                        HStack(spacing: 10) {
                            LedgerCheckbox(isChecked: $closing[contains: app.id], label: String(localized: "Quit \(app.name) and update"))
                            Text("Quit \(app.name) and update")
                                .foregroundStyle(ink)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if closing.contains(app.id) { closing.remove(app.id) }
                            else { closing.insert(app.id) }
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.ledgerButton()
                Button("Update") {
                    start(Set(openApps.map(\.id)).subtracting(closing))
                    dismiss()
                }
                .ledgerPrimaryButton(compact: true)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .cottonSheetBackground()
        .quittableSheet()
        .frame(width: 400)
    }
}
