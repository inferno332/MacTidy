// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct UpdatesView: View {
    let model: UpdatesModel
    @State private var isAskingAll = false
    @State private var quitting: AppUpdate?

    var body: some View {
        VStack(spacing: 0) {
            if model.isChecking {
                PageProgress(message: String(localized: "Asking Homebrew, the App Store and each app's website…"))
            } else if model.updates.isEmpty && !model.hasCoverage {
                PageStart(page: .updates, title: startTitle, message: startMessage) {
                    Button(model.hasChecked && model.problem != nil ? "Try Again" : "Check") { Task { await model.check() } }
                        .startAction()
                }
            } else {
                list
            }
        }
        .navigationSubtitle(subtitle)
        .onAppear(perform: model.dropSettled)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.dropSettled() }
        .sheet(isPresented: $isAskingAll) {
            UpdateAllSheet(count: model.automatic.count, openApps: model.openApps) { left in
                Task { await model.applyAll(leaving: left) }
            }
        }
        .confirmationDialog("Quit \(quitting?.name ?? "") and update?", isPresented: $quitting.isPresent, presenting: quitting) { update in
            Button("Quit \(update.name) and Update") { Task { await model.apply(update) } }
            Button("Cancel", role: .cancel) {}
        } message: { update in
            Text("\(update.name) is open. Save your work first. It will quit, update, and open again.")
        }
        .refreshCommand(model.hasChecked ? String(localized: "Check Again") : String(localized: "Check for Updates"),
                        isEnabled: !model.isChecking && !model.isBusy) { Task { await model.check() } }
    }

    private var list: some View {
        VStack(spacing: 0) {
            if let problem = model.problem { ErrorBanner(message: problem).padding([.horizontal, .top], 20) }
            PageHeader(title: heroTitle, message: heroMessage) {
                if let batch = model.batch {
                    Button("Stop", action: model.stop).disabled(model.isStopping)
                    Text("\(batch.done) of \(batch.total)").monospacedDigit().foregroundStyle(.secondary)
                } else {
                    if model.problem != nil || model.pendingCount == 0 {
                        Button(model.problem != nil ? "Try Again" : "Check Again") { Task { await model.check() } }
                    }
                    if !model.automatic.isEmpty {
                        Button("Update \(model.automatic.count) with Homebrew…") { isAskingAll = true }.disabled(model.isBusy)
                    }
                }
            }
            .padding([.horizontal, .top], 20)
            List {
                section(String(localized: "Apps"), model.visible.filter { !$0.isCommandLine })
                section(String(localized: "Command line tools"), model.visible.filter(\.isCommandLine))
                if !model.hidden.isEmpty { hiddenSection }
                CoverageSections(upToDate: model.upToDate, withoutSource: model.withoutSource)
            }
            .padding(.top, 8)
        }
    }

    private var startTitle: String {
        if !model.hasChecked { return String(localized: "Check for Updates") }
        if model.lastCheck.isOffline { return String(localized: "No connection") }
        return model.problem == nil ? String(localized: "Everything is up to date") : String(localized: "Some apps could not be checked")
    }

    private var startMessage: String {
        model.problem ?? String(localized: "Checking sends the IDs of your App Store apps to Apple and downloads version lists from the websites of other apps.")
    }

    private var heroTitle: String {
        if let batch = model.batch { return String(localized: "Updating \(batch.done + 1) of \(batch.total)") }
        return model.pendingCount == 0 ? String(localized: "Everything is up to date") : String(localized: "\(model.pendingCount) updates")
    }

    private var heroMessage: String {
        model.pendingCount == 0
            ? String(localized: "Nothing is left to install.")
            : String(localized: "\(model.automatic.count) can be installed now with Homebrew. For the rest, open the App Store or the app.")
    }

    private var subtitle: String {
        if model.isChecking { return String(localized: "Checking for updates…") }
        guard model.hasChecked, let date = model.checkedAt else { return String(localized: "Not checked yet") }
        let ago = date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated))
        return String(localized: "\(model.pendingCount) updates · Checked \(ago)")
    }

    @ViewBuilder private func section(_ title: String, _ updates: [AppUpdate]) -> some View {
        if !updates.isEmpty {
            Section(title) {
                ForEach(updates) { update in
                    UpdateRow(update: update, progress: model.progress[update.id], isBusy: model.isBusy,
                              skipVersion: { model.skipVersion(update) }, ignoreApp: { model.ignoreApp(update) }) {
                        if model.isOpen(update) { quitting = update } else { Task { await model.apply(update) } }
                    }
                }
            }
        }
    }

    private var hiddenSection: some View {
        Section {
            DisclosureGroup("Hidden (\(model.hidden.count))") {
                ForEach(model.hidden) { update in
                    LabeledContent {
                        Button("Show Again") { model.showAgain(update) }
                    } label: {
                        Text(update.name)
                        Text(reason(for: update)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func reason(for update: AppUpdate) -> String {
        if case let .version(version) = model.skipped.reason(for: update) { return String(localized: "Skipped version \(version)") }
        return String(localized: "Ignored")
    }
}
