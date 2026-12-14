// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct UpdatesView: View {
    let model: UpdatesModel
    @State private var isConfirming = false

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.error { ErrorBanner(message: error).padding(20) }
            if model.isChecking {
                PageProgress(page: .updates, message: String(localized: "Asking Homebrew, the App Store and each app's website…"))
            } else if model.visible.isEmpty {
                PageStart(page: .updates, title: model.hasChecked ? String(localized: "Everything is up to date") : String(localized: "Check for Updates"),
                          message: String(localized: "Checking sends the IDs of your App Store apps to Apple and downloads version lists from the websites of other apps.")) {
                    Button("Check") { Task { await model.check() } }.buttonStyle(.borderedProminent)
                    if model.hiddenCount > 0 { Button("Show \(model.hiddenCount) Skipped", action: model.showIgnored) }
                }
            } else {
                PageHero(page: .updates, title: String(localized: "\(model.visible.count) updates"),
                         message: String(localized: "\(model.automatic.count) can be installed now with Homebrew. For the rest, open the App Store or the app.")) {
                    if model.hiddenCount > 0 { Button("Show \(model.hiddenCount) Skipped", action: model.showIgnored) }
                    Button("Update \(model.automatic.count) with Homebrew…") { isConfirming = true }
                        .disabled(model.automatic.isEmpty || model.upgrading != nil)
                }
                .padding([.horizontal, .top], 20)
                List {
                    section(String(localized: "Apps"), model.visible.filter { !$0.isCommandLine })
                    section(String(localized: "Command line tools"), model.visible.filter(\.isCommandLine))
                }
                .padding(.top, 8)
                .disabled(model.upgrading != nil)
            }
        }
        .navigationSubtitle(subtitle)
        .confirmationDialog("Update \(model.automatic.count) with Homebrew?", isPresented: $isConfirming) {
            Button("Update") { Task { await model.applyAll() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Save your work in these apps first. Apps that need an administrator password will report an error and be skipped.")
        }
        .refreshCommand(model.hasChecked ? String(localized: "Check Again") : String(localized: "Check for Updates"),
                        isEnabled: !model.isChecking && model.upgrading == nil) { Task { await model.check() } }
    }

    private var subtitle: String {
        if model.isChecking { return String(localized: "Checking for updates…") }
        return model.hasChecked ? String(localized: "\(model.visible.count) updates") : String(localized: "Not checked yet")
    }

    @ViewBuilder private func section(_ title: String, _ updates: [AppUpdate]) -> some View {
        if !updates.isEmpty {
            Section(title) {
                ForEach(updates) { update in
                    UpdateRow(update: update, isUpgrading: model.upgrading == update.id, ignore: { model.ignore(update) }) { Task { await model.apply(update) } }
                }
            }
        }
    }
}
