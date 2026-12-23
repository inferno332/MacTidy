// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct StartupView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    let model: StartupModel
    @Binding var page: Page
    @State private var pending: StartupItem?
    @State private var query = ""
    @State private var filter = Filter.all
    @AppStorage("startupSheetExpanded") private var isTableExpanded = false

    private enum Filter: CaseIterable, Hashable {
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
        let toggleable = shown.filter(\.canToggle)
        let viewOnly = shown.filter { !$0.canToggle }
        let muted = Surface.muted(scheme)
        let rule = Surface.hairline(scheme)

        SlidingCottonSheet(mode: isTableExpanded ? .expandedTable : .split) {
            VStack(spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    strip(searchWidth: 190, showsFilters: true)
                    strip(searchWidth: 138, showsFilters: true)
                    strip(searchWidth: 138, showsFilters: false)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                }

                if let error = model.error {
                    ErrorBanner(message: error)
                        .padding(.horizontal, 24)
                        .padding(.top, 14)
                }

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        LedgerSectionHeader(
                            title: String(localized: "Run in the background at login"),
                            detail: "\(toggleable.count)",
                            horizontalPadding: 24
                        )
                        StartupGroupList(items: toggleable, model: model, pending: $pending)

                        LedgerSectionHeader(
                            title: String(localized: "System services and security software"),
                            detail: "\(viewOnly.count)",
                            horizontalPadding: 24
                        )
                        .padding(.top, 8)
                        StartupGroupList(items: viewOnly, model: model, pending: $pending)
                        Text("View only. System services need administrator rights. Security software is left to its vendor.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(muted)
                            .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }

                    if !embedded.isEmpty {
                        LedgerSectionHeader(
                            title: String(localized: "Built into apps"),
                            detail: "\(embedded.count)",
                            horizontalPadding: 24
                        )
                        .padding(.top, 8)
                        ForEach(embedded) { EmbeddedItemRow(item: $0, runtime: model.embeddedRuntimes[$0.id]) }
                        Text("View only. Turn these off in System Settings or in the settings of the app.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(muted)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
                    }

                    LedgerSectionHeader(
                        title: String(localized: "Apps opened at login"),
                        horizontalPadding: 24
                    )
                    .padding(.top, 8)
                    HStack {
                        Text("macOS does not let other apps read this list.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(muted)
                        Spacer()
                        Link("Open System Settings", destination: URL(
                            string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Surface.ink(scheme))
                            .underline()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(model.changing != nil)
            }
        } wideStage: {
            SystemScene(startup: model, page: $page, showsOnlyEnabled: Binding(
                get: { filter == .on },
                set: { filter = $0 ? .on : .all }
            ))
        }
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

    private func strip(searchWidth: CGFloat, showsFilters: Bool) -> some View {
        LedgerPageStrip {
            SystemSubPicker(page: $page)
        } trailing: {
            HStack(spacing: 6) {
                LedgerSearchField(text: $query, prompt: String(localized: "Search startup items"), width: searchWidth)
                if showsFilters {
                    LedgerSegmentedControl(
                        selection: $filter,
                        options: Filter.allCases.map { ($0, $0.title) }
                    )
                }
                CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                LedgerRefreshButton(title: String(localized: "Refresh"), isEnabled: !model.isLoading) {
                    Task { await model.show() }
                }
            }
        }
    }

    private var filterKey: String {
        switch filter {
        case .all: "all"
        case .on: "on"
        case .new: "new"
        case .broken: "broken"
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
