// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct StartupView: View {
    @Environment(HistoryStore.self) private var history
    let model: StartupModel
    @State private var pending: StartupItem?
    @State private var query = ""
    @State private var filter = Filter.all

    private enum Filter: CaseIterable {
        case all, on, new, broken
        var title: String {
            switch self {
            case .all: String(localized: "All")
            case .on: String(localized: "On")
            case .new: String(localized: "New")
            case .broken: String(localized: "Broken")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.error { ErrorBanner(message: error).padding(20) }
            List {
                Section {
                    StartupGroupList(items: shown.filter(\.canToggle), model: model, pending: $pending)
                } header: {
                    LedgerSectionHeader(title: String(localized: "Run in the background at login"),
                                        detail: "\(shown.filter(\.canToggle).count)")
                        .padding(.top, 14).padding(.bottom, 4)
                }
                Section {
                    StartupGroupList(items: shown.filter { !$0.canToggle }, model: model, pending: $pending)
                } header: {
                    LedgerSectionHeader(title: String(localized: "System services and security software"),
                                        detail: "\(shown.filter { !$0.canToggle }.count)")
                        .padding(.top, 18).padding(.bottom, 4)
                } footer: {
                    Text("View only. System services need administrator rights. Security software is left to its vendor.")
                        .font(.callout).foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                if !embedded.isEmpty {
                    Section {
                        ForEach(embedded) { EmbeddedItemRow(item: $0, runtime: model.embeddedRuntimes[$0.id]) }
                    } header: {
                        LedgerSectionHeader(title: String(localized: "Built into apps"),
                                            detail: "\(embedded.count)")
                            .padding(.top, 18).padding(.bottom, 4)
                    } footer: {
                        Text("View only. Turn these off in System Settings or in the settings of the app.")
                            .font(.callout).foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
                Section {
                    LabeledContent {
                        Link("Open System Settings", destination: URL(
                            string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                    } label: {
                        Text("macOS does not let other apps read this list.").foregroundStyle(.secondary)
                    }
                } header: {
                    LedgerSectionHeader(title: String(localized: "Apps opened at login"))
                        .padding(.top, 18).padding(.bottom, 4)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
            .disabled(model.changing != nil)
        }
        .searchable(text: $query, prompt: "Search startup items")
        .toolbar {
            Picker("Show", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { Text($0.title) }
            }
            .pickerStyle(.menu)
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

    private var shown: [StartupItem] {
        model.items.filter { (query.isEmpty || $0.matches(query)) && passes($0) }
    }

    /// Only launchd's answer is known about these, so they are never "new" or "broken".
    private var embedded: [EmbeddedItem] {
        model.embedded.filter { item in
            (query.isEmpty || item.matches(query)) && (filter == .all || filter == .on && model.embeddedRuntimes[item.id]?.isLoaded == true)
        }
    }

    private func passes(_ item: StartupItem) -> Bool {
        switch filter {
        case .all: true
        case .on: item.isEnabled
        case .new: model.newLabels.contains(item.label)
        case .broken: item.isProgramMissing || model.runtimes[item.id]?.failureCode != nil
        }
    }

    private var question: String {
        let name = pending?.label ?? ""
        return String(localized: "Move the startup item “\(name)” to the Trash?")
    }
}
