// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct StartupView: View {
    @Environment(HistoryStore.self) private var history
    let model: StartupModel
    @State private var pending: StartupItem?

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.error { ErrorBanner(message: error).padding(20) }
            List {
                Section("Run in the background at login") {
                    ForEach(model.items.filter(\.canToggle)) { item in
                        StartupRow(item: item, isChanging: model.changing == item.id, isNew: model.newLabels.contains(item.label),
                                   remove: item.scope == .user ? { pending = item } : nil) { Task { await model.toggle(item) } }
                    }
                }
                Section {
                    ForEach(model.items.filter { !$0.canToggle }) { item in
                        StartupRow(item: item, isChanging: false, isNew: model.newLabels.contains(item.label), toggle: {})
                    }
                } header: {
                    Text("System services")
                } footer: {
                    Text("View only. Changing these needs administrator rights.").font(.callout).foregroundStyle(.secondary)
                }
                Section("Apps opened at login") {
                    LabeledContent {
                        Link("Open System Settings", destination: URL(
                            string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                    } label: {
                        Text("macOS does not let other apps read this list.").foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(model.changing != nil)
        }
        .navigationSubtitle("\(model.items.count { $0.isEnabled }) items on")
        .refreshCommand(String(localized: "Refresh"), isEnabled: !model.isLoading) { Task { await model.show() } }
        .task { await model.show() }
        .onDisappear(perform: model.close)
        .confirmationDialog(question, isPresented: $pending.isPresent, presenting: pending) { item in
            Button("Move to Trash", role: .destructive) { Task { await model.removeBroken(item, using: history) } }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("The program \(item.program) is no longer on this Mac. You can restore the item in History.")
        }
    }

    private var question: String {
        let name = pending?.label ?? ""
        return String(localized: "Move the startup item “\(name)” to the Trash?")
    }
}
