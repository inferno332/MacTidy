// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import QuickLook
import SwiftUI
import RolyArt
import RolyCore

struct CleanView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    @Bindable var model: CleanModel
    @State private var filter = CleanFilter()
    @State private var focusedID: CleanItem.ID?
    @State private var previewed: URL?
    /// The scope under the pointer, in the list or in the scene.
    @State private var highlighted: CleanScope?
    /// The scope just clicked in the scene, until the list has scrolled to it.
    @State private var revealed: CleanScope?
    /// The groups that are open. Those to review first start closed.
    @State private var expanded = Set(CleanCategory.allCases.filter(\.isRebuildable))
    /// The user chose to look at the list before the scan ended.
    @State private var isPeeking = false
    @AppStorage("cleanSheetExpanded") private var isTableExpanded = false
    @FocusState private var isListFocused: Bool

    var body: some View {
        let sheetMode: CottonSheetMode = (showsList && isTableExpanded) ? .expandedTable : .split

        SlidingCottonSheet(mode: sheetMode) {
            VStack(spacing: 0) {
                if showsList {
                    resultsStrip
                } else if model.isScanning {
                    LedgerPageStrip(icon: .dustBall, title: String(localized: "Clean Up"), subtitle: subtitle)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                    }
                }

                notices

                if model.isScanning && !showsList {
                    scanningState.transition(.unfold)
                } else if !showsList {
                    startBroadsheet.transition(.unfold)
                } else {
                    resultsPage.transition(.unfold)
                }
            }
        } wideStage: {
            CleanScene(model: model, filter: filter, highlighted: $highlighted, reveal: reveal)
        }
        .motion(Motion.settle, value: model.result == nil)
        .motion(Motion.settle, value: showsList)
        .onChange(of: model.isScanning) { if !model.isScanning { isPeeking = false } }
        // The row or label under the pointer can go away without telling.
        .onDisappear { highlighted = nil }
        .onChange(of: showsList) { highlighted = nil }
        .onChange(of: isTableExpanded) { highlighted = nil }
        .onChange(of: filter.search) { highlighted = nil }
        .onChange(of: model.isMoving) { highlighted = nil }
        .onAppear {
            model.checkMole()
            model.checkOpenApps()
            model.checkFreeSpace()
            if UserDefaults.standard.bool(forKey: CleanModel.hasScannedOnceKey),
               !model.hasScanned, !model.isScanning, !model.isStopped, model.result == nil {
                model.scan()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.checkMole()
            model.checkFreeSpace()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in model.checkOpenApps() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in model.checkOpenApps() }
        .refreshCommand(model.hasScanned ? String(localized: "Scan Again") : String(localized: "Scan Mac"), isEnabled: !model.isScanning && !model.isMoving, run: model.scan)
    }

    /// A scan of the whole Mac tells its story on the start page. The list opens when it ends, or on request.
    private var showsList: Bool {
        model.hasResults && (!model.isScanning || isPeeking || !model.progress.isFullScan)
    }

    @ViewBuilder private var notices: some View {
        if let result = model.result {
            RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20).transition(.rise)
        }
        ForEach(model.warnings, id: \.self) { ErrorBanner(message: $0).padding([.horizontal, .top], 20) }
        AccessNotice(message: String(localized: "macOS limits what Roly can see, so some caches may be missing from the results."))
            .padding([.horizontal, .top], 20)
        if model.isMoleMissing { MissingMoleNotice().padding([.horizontal, .top], 20) }
        if let skipped = model.skipped { SkippedNotice(title: skipped.title, undo: model.undoSkip).padding([.horizontal, .top], 20) }
    }

    // MARK: - Editorial Cotton Sheet Start State

    private var startBroadsheet: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.hairline(scheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(String(localized: "Clean Up").uppercased())
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(Page.clean.accent(scheme))

                    Text(startVerse)
                        .font(.system(size: 34, weight: .heavy))
                        .tracking(-1.0)
                        .lineSpacing(-2)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    Text(model.hasScanned
                         ? String(localized: "Everything looks clear right now. Scan again anytime to check caches and build folders.")
                         : String(localized: "Caches, build folders, installer files, data from removed apps and old AI sessions. Scanning only looks. Nothing moves to the Trash until you select it."))
                        .font(.system(size: 13.5))
                        .foregroundStyle(muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)

                    HStack(spacing: 10) {
                        Button(action: model.scan) {
                            HStack(spacing: 5) {
                                Text(model.hasScanned ? "Scan Again" : "Scan Mac")
                                Text(verbatim: "→")
                            }
                        }
                        .startAction()
                    }
                    .padding(.top, 18)
                }
                .padding(.horizontal, 28)
                .padding(.top, 26)
                .padding(.bottom, 22)

                if !history.batches.isEmpty {
                    Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28)
                    HStack(spacing: 14) {
                        MovedSoFar()
                        Spacer(minLength: 8)
                        Button(Page.history.title) {
                            PageRequest.shared.page = .history
                        }
                        .ledgerGhostButton(compact: true)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                }

                Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28)
                scanScopeList
            }
        }
    }

    private var scanScopeList: some View {
        let rule = Surface.hairline(scheme)
        let muted = Surface.muted(scheme)
        let ink = Surface.ink(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("SCAN SCOPE")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(ink)
                Spacer()
                Text("Preview before moving")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28) }

            ForEach(CleanScope.allCases) { scopeRow($0) }

            Text("System files and open apps are protected by default.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(muted)
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
        }
    }

    private func scopeRow(_ scope: CleanScope) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let isHighlighted = highlighted == scope
        // While it scans, the rows it has not reached stay quiet.
        let isQuiet = model.isScanning && model.progress.currentScope != scope && !model.progress.isDone(with: scope)
            && model.items(in: scope).isEmpty

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(scope.title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(ink)
                Spacer(minLength: 8)
                if model.isScanning {
                    scopeStatus(scope)
                } else {
                    Text(scope.tag.uppercased())
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.5)
                        .foregroundStyle(muted)
                }
            }
            Text(scope.note)
                .font(.system(size: 12))
                .foregroundStyle(muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(isQuiet ? 0.6 : 1)
        .padding(.horizontal, 28)
        .padding(.vertical, 13)
        .background(isHighlighted ? Surface.tintWash(.brand, scheme) : .clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 28) }
        .contentShape(.rect)
        .onHover { hover(scope, $0) }
        .motion(Motion.press, value: isHighlighted)
        .motion(Motion.settle, value: isQuiet)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func scopeStatus(_ scope: CleanScope) -> some View {
        let size = model.items(in: scope).reduce(0) { $0 + $1.size }
        let isCovered = model.progress.covers(scope)
        let isDone = isCovered && model.progress.isDone(with: scope)
        HStack(spacing: 5) {
            if size > 0 {
                Text(bytes(size))
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Surface.ink(scheme))
            } else {
                Text(!isCovered ? "Skipped" : isDone ? "Nothing found" : model.progress.currentScope == scope ? "Looking…" : "Waiting")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Surface.muted(scheme))
            }
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Surface.ok(scheme))
                .opacity(isDone ? 1 : 0)
                .accessibilityLabel(Text("Done"))
                .accessibilityHidden(!isDone)
        }
        // One word replaces another in the same place, so a fade would show both.
        .transaction { $0.animation = nil }
    }

    /// Opens the groups of `scope` and closes the others, so they are all that the list shows. With many rows
    /// above them, a scroll alone can end in the wrong place. False when they were not all open before.
    private func reveal(_ scope: CleanScope) -> Bool {
        let shown = scope.categories.filter { !filter.apply(to: model.items[$0] ?? []).isEmpty }
        let wasOpen = filter.isSearching || expanded.isSuperset(of: shown)
        withMotion(Motion.settle) { expanded = Set(shown) }
        revealed = scope
        return wasOpen
    }

    /// Lights the object that stands for `scope` in the scene.
    private func hover(_ scope: CleanScope, _ isInside: Bool) {
        if isInside { highlighted = scope } else if highlighted == scope { highlighted = nil }
    }

    // MARK: - Scanning State

    private var scanningState: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("CLEAN UP · SCANNING")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(muted)
                    Text(model.progress.label)
                        .font(.system(size: 26, weight: .heavy))
                        .tracking(-0.6)
                        .foregroundStyle(ink)
                        .lineLimit(2)
                    HStack(spacing: 12) {
                        ScanProgressBar(progress: model.progress)
                            .frame(maxWidth: 260)
                        Button("Stop", action: model.stop)
                            .ledgerButton()
                            .keyboardShortcut(.cancelAction)
                        if model.hasResults {
                            Button("Show Results So Far") { isPeeking = true }
                                .ledgerGhostButton(compact: true)
                                .transition(.opacity)
                        }
                    }
                    Text("Scanning only looks. Nothing moves to the Trash until you choose it.")
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 26)

                scanScopeList
            }
        }
    }

    // MARK: - Results Chrome & List

    private var resultsStrip: some View {
        LedgerPageStrip(icon: .dustBall, title: String(localized: "Clean Up"), subtitle: subtitle) {
            HStack(spacing: 6) {
                LedgerSearchField(text: $filter.search, prompt: String(localized: "Search items"), width: isTableExpanded ? 190 : 140)
                if isTableExpanded {
                    LedgerSegmentedControl(
                        selection: $filter.order,
                        options: [
                            (CleanFilter.Order.size, String(localized: "Size")),
                            (CleanFilter.Order.name, String(localized: "Name")),
                        ]
                    )
                    .help("Change the order inside each group")
                    Button("Copy List", systemImage: "doc.on.doc", action: copyList)
                        .ledgerButton()
                        .disabled(model.items.isEmpty)
                        .help("Copy the selected items, or all shown when none is selected, as a Markdown table")
                }
                CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                LedgerRefreshButton(
                    title: model.hasScanned ? String(localized: "Scan Again") : String(localized: "Scan Mac"),
                    isEnabled: !model.isScanning && !model.isMoving,
                    action: model.scan
                )
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
        }
    }

    private var resultsPage: some View {
        VStack(spacing: 0) {
            resultsSummaryBand
            if hiddenCount > 0 {
                Text("\(hiddenCount) selected items are hidden by the search.")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Surface.muted(scheme))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Surface.edge(scheme)).frame(height: 1)
                    }
            }
            list
            let moving = model.moving
            TrashBar(
                count: moving.count,
                size: moving.reduce(0) { $0 + $1.size },
                isWorking: model.isMoving || model.isScanning,
                question: hiddenCount == 0
                    ? String(localized: "Move the selected items to the Trash?")
                    : String(localized: "Move the selected items to the Trash, including \(hiddenCount) hidden by the search?"),
                warning: syncWarning(moving),
                freeSpace: model.freeSpace
            ) {
                await model.moveSelected(using: history)
            }
        }
    }

    private var resultsSummaryBand: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        let ready = model.readySize, inUse = model.inUseSize, review = model.reviewSize
        // What the large number leaves out.
        let more = [
            ready > 0 && inUse > 0 ? String(localized: "\(bytes(inUse)) more once you quit open apps") : nil,
            ready + inUse > 0 && review > 0 ? String(localized: "\(bytes(review)) to review first") : nil,
        ].compactMap(\.self)

        return HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    let shown = bytes(ready > 0 ? ready : inUse > 0 ? inUse : review)
                    Text(shown)
                        .figure(shown, size: .system(size: 24, weight: .heavy))
                        .foregroundStyle(ink)
                    Group {
                        if ready > 0 {
                            Text("safe to clean now")
                        } else if inUse > 0 {
                            Text("safe to clean once you quit the apps using it")
                        } else {
                            Text("to review first")
                        }
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                }
                if !more.isEmpty {
                    Text(verbatim: more.joined(separator: " · "))
                        .font(.system(size: 11.5))
                        .foregroundStyle(muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if model.isScanning {
                    HStack(spacing: 6) {
                        ScanProgressBar(progress: model.progress).frame(width: 140)
                        // Before the text, whose width changes with every step.
                        Button("Stop", action: model.stop).ledgerButton().keyboardShortcut(.cancelAction)
                        Text(model.progress.label).font(.system(size: 11.5)).foregroundStyle(muted).lineLimit(1)
                    }
                    .padding(.top, 3)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                if hasUnselectedRecommended {
                    Button("Select Recommended") {
                        model.select(CleanCategory.allCases.filter(\.isRebuildable), matching: filter)
                    }
                    .ledgerPrimaryButton(compact: true)
                    .disabled(model.isMoving)
                    .help("Recommended selects only caches that apps and tools create again")
                }
                selectMenu
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }
    }

    private var list: some View {
        let managed = model.managed.filter(filter.matches)
        return ScrollViewReader { proxy in
            List(selection: $focusedID) {
                ForEach(CleanScope.allCases.flatMap(\.categories)) { category in
                    let items = filter.apply(to: model.items[category] ?? [])
                    let isAgeShown = category == .aiSession && model.hasScanned && !filter.isSearching
                    if !items.isEmpty || isAgeShown {
                        CleanSection(
                            category: category,
                            items: items,
                            selection: $model.selection,
                            focusedID: focusedID,
                            isHighlighted: highlighted == CleanScope(category),
                            isExpanded: $expanded[contains: category],
                            hover: { hover(CleanScope(category), $0) },
                            isSearching: filter.isSearching,
                            openApps: model.openApps,
                            quit: { app in Task { await model.quit(app) } },
                            protect: model.protect,
                            preview: { previewed = $0 }
                        ) {
                            if isAgeShown {
                                SessionAgeMenu(days: model.sessionDays, change: model.listSessions).disabled(model.isScanning || model.isMoving)
                            }
                        }
                    }
                }
                if !managed.isEmpty { ManagedSection(items: managed, isSearching: filter.isSearching) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if filter.isSearching, managed.isEmpty, !model.items.values.joined().contains(where: filter.matches) {
                    ContentUnavailableView.search(text: filter.search)
                }
            }
            .motion(Motion.settle, value: model.items.values.reduce(0) { $0 + $1.count })
            .focused($isListFocused)
            .background {
                Button("All Shown", action: selectShown).keyboardShortcut("a").disabled(!isListFocused)
                    .opacity(0).accessibilityHidden(true)
            }
            .onKeyPress(.space) {
                guard let url = model.items.values.joined().first(where: { $0.id == focusedID })?.previewURL else { return .ignored }
                previewed = previewed == nil ? url : nil
                return .handled
            }
            .quickLookPreview($previewed)
            .onChange(of: revealed) {
                guard let scope = revealed else { return }
                revealed = nil
                guard let first = scope.categories.first(where: { !filter.apply(to: model.items[$0] ?? []).isEmpty }) else { return }
                // Once the other groups have closed, the rows are where the list thinks they are.
                Task {
                    try? await Task.sleep(for: .milliseconds(Motion.reducesMotion ? 50 : 450))
                    withMotion(Motion.settle) { proxy.scrollTo(first, anchor: .top) }
                }
            }
        }
    }

    private var startVerse: String {
        if let result = model.result, !result.moved.isEmpty {
            return String(localized: "Done. \(bytes(result.movedSize)) went to the Trash.")
        }
        return model.hasScanned
            ? String(localized: "All tidy. Nothing to clean up.")
            : String(localized: "Clutter gathers where no one looks.")
    }

    private var hasUnselectedRecommended: Bool {
        let ids = CleanCategory.allCases.filter(\.isRebuildable).flatMap(selectable(in:))
        return !ids.isEmpty && !Set(ids).isSubset(of: model.selection)
    }

    private var selectMenu: some View {
        LedgerMenuButton(title: String(localized: "Select")) {
            Button("Recommended") { model.select(CleanCategory.allCases.filter(\.isRebuildable), matching: filter) }
            Button("All Shown", action: selectShown)
            Button("None") { model.selection = [] }
        }
        .help("Recommended selects only caches that apps and tools create again")
    }

    private func selectable(in category: CleanCategory) -> [CleanItem.ID] {
        filter.apply(to: model.items[category] ?? []).filter { model.openApps.owner(of: $0) == nil }.map(\.id)
    }

    private func selectShown() { model.select(CleanCategory.allCases, matching: filter) }

    private func copyList() {
        let rows = CleanCategory.allCases.flatMap { category in
            let items = model.items[category] ?? []
            return model.selection.isEmpty ? filter.apply(to: items) : items.filter { model.selection.contains($0.id) }
        }
        Clipboard.copy(rows.markdownTable(category: \.title))
    }

    private func syncWarning(_ moving: [CleanItem]) -> String? {
        let count = moving.count(where: \.isSynced)
        return count == 0 ? nil : String(localized: "\(count) items are in iCloud and will also be removed from your other devices.")
    }

    private var hiddenCount: Int { model.selected.count { !filter.matches($0) } }

    private var subtitle: String {
        if model.isScanning { return String(localized: "Scanning…") }
        if model.isStopped { return String(localized: "Stopped, found \(bytes(model.totalSize))") }
        return model.hasScanned || !model.items.isEmpty ? String(localized: "Found \(bytes(model.totalSize))") : String(localized: "Not scanned yet")
    }
}
