// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct UpdatesView: View {
    private enum Filter: Hashable {
        case all, apps, cli
    }

    let model: UpdatesModel
    @Binding var page: Page
    @State private var isAskingAll = false
    @State private var quitting: AppUpdate?
    @State private var filter = Filter.all
    @State private var search = ""
    @State private var isHiddenExpanded = false
    @AppStorage("updatesSheetExpanded") private var isTableExpanded = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let hasItems = !model.isChecking && (!model.updates.isEmpty || model.hasCoverage)
        SlidingCottonSheet(mode: (hasItems && isTableExpanded) ? .expandedTable : .split) {
            VStack(spacing: 0) {
                topStrip
                if model.isChecking {
                    updatesHero(
                        title: String(localized: "Checking for Updates…"),
                        message: String(localized: "Asking Homebrew, the App Store and each app's website…"),
                        isChecking: true
                    )
                } else if model.updates.isEmpty && !model.hasCoverage {
                    updatesHero(title: startTitle, message: startMessage, isChecking: false)
                } else {
                    list
                }
            }
        } wideStage: {
            CottonKnollingStage(parcels: hasItems ? sceneItems : [], box: model.isChecking ? .open : .closed) { id in
                search = search.caseInsensitiveCompare(id) == .orderedSame ? "" : id
                // The parcel may be one that the filter hides.
                filter = .all
            }
        }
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

    private var sceneItems: [SceneItem] {
        Array(model.visible.prefix(5)).map { update in
            SceneItem(
                id: update.name,
                title: update.name,
                detail: update.latest,
                weight: 0.7,
                selected: search.caseInsensitiveCompare(update.name) == .orderedSame ? 1 : 0
            )
        }
    }

    private func updatesHero(title: String, message: String, isChecking: Bool) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Page.updates.accent(scheme))
                            .frame(width: 7, height: 7)
                        Text(String(localized: "Updates").uppercased())
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(muted)
                    }
                    Text(title)
                        .font(.system(size: 28, weight: .heavy))
                        .tracking(-0.7)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(muted)
                        .frame(maxWidth: 380, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                    if !isChecking {
                        HStack(spacing: 10) {
                            Button(model.hasChecked && model.problem != nil ? "Try Again" : "Check") { Task { await model.check() } }
                                .startAction()
                        }
                        .padding(.top, 18)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 22)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var hasList: Bool {
        !model.isChecking && (!model.updates.isEmpty || model.hasCoverage)
    }

    private var topStrip: some View {
        ViewThatFits(in: .horizontal) {
            strip(subtitle: subtitle, showsFilters: hasList)
            strip(subtitle: nil, showsFilters: hasList)
            // Beside the scene in a small window the filters get a row of their own.
            VStack(spacing: 0) {
                strip(subtitle: nil, showsFilters: false)
                HStack(spacing: 8) { filters(searchWidth: nil) }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 10)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
        }
    }

    @ViewBuilder private func filters(searchWidth: CGFloat?) -> some View {
        LedgerSearchField(text: $search, prompt: String(localized: "Search updates"), width: searchWidth)

        LedgerSegmentedControl(
            selection: $filter,
            options: [
                (.all, String(localized: "All")),
                (.apps, String(localized: "Apps")),
                (.cli, String(localized: "CLI")),
            ]
        )
    }

    private func strip(subtitle: String?, showsFilters: Bool) -> some View {
        LedgerPageStrip {
            AppsSubPicker(page: $page, updatesCount: model.pendingCount, subtitle: subtitle)
        } trailing: {
            HStack(spacing: 8) {
                if showsFilters { filters(searchWidth: 140) }
                if hasList {
                    if model.batch != nil {
                        Button("Stop", systemImage: "stop.fill", action: model.stop)
                            .ledgerButton()
                            .disabled(model.isStopping)
                            .help("Stop after the current update")
                    } else if !model.automatic.isEmpty {
                        Button(String(localized: "Update All (\(model.automatic.count))…")) { isAskingAll = true }
                            .ledgerPrimaryButton(compact: true)
                            .fixedSize()
                            .disabled(model.isBusy)
                            .help("Update the \(model.automatic.count) apps and tools that Homebrew can update. For the rest, open the App Store or the app.")
                    }

                    CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                }

                LedgerRefreshButton(
                    title: model.hasChecked ? String(localized: "Check Again") : String(localized: "Check for Updates"),
                    isEnabled: !model.isChecking && !model.isBusy
                ) { Task { await model.check() } }
            }
        }
    }

    private var list: some View {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = needle.isEmpty ? model.visible : model.visible.filter { $0.name.localizedCaseInsensitiveContains(needle) }
        let appUpdates = matching.filter { !$0.isCommandLine }
        let cliUpdates = matching.filter(\.isCommandLine)
        let showApps = filter == .all || filter == .apps
        let showCLI = filter == .all || filter == .cli

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let problem = model.problem {
                    ErrorBanner(message: problem)
                        .padding(.horizontal, 24)
                        .padding(.top, 14)
                }
                if showApps {
                    section(String(localized: "Apps"), appUpdates)
                }
                if showCLI {
                    section(String(localized: "Command line tools"), cliUpdates)
                }
                if needle.isEmpty, filter == .all, !model.hidden.isEmpty {
                    hiddenSection
                }
                if needle.isEmpty, filter == .all {
                    CoverageSections(upToDate: model.upToDate, withoutSource: model.withoutSource)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay {
            if !needle.isEmpty, !showApps || appUpdates.isEmpty, !showCLI || cliUpdates.isEmpty {
                ContentUnavailableView.search(text: search)
            } else if filter == .apps && appUpdates.isEmpty || filter == .cli && cliUpdates.isEmpty {
                ContentUnavailableView(
                    filter == .apps ? "No app updates" : "No command line tool updates", systemImage: "checkmark.circle")
            }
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

    private var subtitle: String {
        if model.isChecking { return String(localized: "Checking for updates…") }
        if let batch = model.batch { return String(localized: "Updating \(min(batch.done + 1, batch.total)) of \(batch.total)") }
        guard model.hasChecked, let date = model.checkedAt else { return String(localized: "Not checked yet") }
        let ago = date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated))
        return model.pendingCount == 0
            ? String(localized: "Everything is up to date · Checked \(ago)")
            : String(localized: "Last checked \(ago)")
    }

    @ViewBuilder private func section(_ title: String, _ updates: [AppUpdate]) -> some View {
        if !updates.isEmpty {
            LedgerSectionHeader(title: title, detail: "\(updates.count)", horizontalPadding: 24)
            ForEach(updates) { update in
                UpdateRow(update: update, progress: model.progress[update.id], isBusy: model.isBusy,
                          skipVersion: { model.skipVersion(update) }, ignoreApp: { model.ignoreApp(update) }) {
                    if model.isOpen(update) { quitting = update } else { Task { await model.apply(update) } }
                }
            }
        }
    }

    private var hiddenSection: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            Button { withMotion(Motion.settle) { isHiddenExpanded.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(muted)
                        .rotationEffect(.degrees(isHiddenExpanded ? 90 : 0))
                    Text("Hidden (\(model.hidden.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ink)
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

            if isHiddenExpanded {
                ForEach(model.hidden) { update in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(update.name)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(ink)
                            Text(reason(for: update))
                                .font(.system(size: 11.5))
                                .foregroundStyle(muted)
                        }
                        Spacer()
                        Button("Show Again") { model.showAgain(update) }
                            .ledgerButton()
                    }
                    .padding(.leading, 42)
                    .padding(.trailing, 24)
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.leading, 42).padding(.trailing, 24) }
                    .transition(.unfold)
                }
            }
        }
    }

    private func reason(for update: AppUpdate) -> String {
        if case let .version(version) = model.skipped.reason(for: update) { return String(localized: "Skipped version \(version)") }
        return String(localized: "Ignored")
    }
}
