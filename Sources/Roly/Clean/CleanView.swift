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
    @FocusState private var isListFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if model.hasResults {
                resultsStrip
            } else if model.isScanning {
                LedgerPageStrip(icon: .dustBall, title: String(localized: "Clean Up"), subtitle: subtitle) {
                    Button("Stop", action: model.cancel).ledgerButton()
                }
            }

            notices

            if model.isScanning && !model.hasResults {
                scanningState
            } else if !model.hasResults {
                startBroadsheet
            } else {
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
                TrashBar(count: moving.count, size: moving.reduce(0) { $0 + $1.size },
                         isWorking: model.isMoving || model.isScanning, question: hiddenCount == 0 ? String(localized: "Move the selected items to the Trash?")
                            : String(localized: "Move the selected items to the Trash, including \(hiddenCount) hidden by the search?"),
                         warning: syncWarning(moving), freeSpace: model.freeSpace) {
                    await model.moveSelected(using: history)
                }
            }
        }
        // The summary arrives and leaves in place, instead of pushing the page down at once.
        .motion(Motion.settle, value: model.result == nil)
        .onAppear {
            model.checkMole()
            model.checkOpenApps()
            model.checkFreeSpace()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.checkMole()
            model.checkFreeSpace()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in model.checkOpenApps() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in model.checkOpenApps() }
        .refreshCommand(model.hasScanned ? String(localized: "Scan Again") : String(localized: "Scan Mac"), isEnabled: !model.isScanning && !model.isMoving, run: model.scan)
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

    // MARK: - Full-Bleed Editorial Broadsheet Start State

    private var startBroadsheet: some View {
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // 1. Full-bleed Living 16-bit Workshop Diorama (no card, torn paper on left)
                let startPhase: WorkshopScene.Phase = if let result = model.result, !result.moved.isEmpty { .done }
                    else if model.hasScanned { .empty } else { .idle }
                ZStack(alignment: .topLeading) {
                    WorkshopScene(piles: [], phase: startPhase, reserve: 468, paperOverride: paper) { _ in
                        if !model.isScanning && !model.isMoving { model.scan() }
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) {
                            PixelBadgeView(icon: .dustBall)
                                .frame(width: 15, height: 15)
                            Text("CLEAN UP · TRASH-ONLY PREVIEW")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(muted)
                        }

                        Text(startVerse)
                            .font(.system(size: 32, weight: .heavy))
                            .tracking(-0.9)
                            .lineSpacing(-2)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)

                        Text(model.hasScanned
                             ? String(localized: "Everything looks clear right now. Scan again anytime to check caches and build folders.")
                             : String(localized: "Caches, build folders, installer files, data from removed apps and old AI sessions. Scanning only looks. Nothing moves to the Trash until you select it."))
                            .font(.system(size: 13))
                            .foregroundStyle(muted)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)

                        Spacer(minLength: 14)

                        HStack(spacing: 10) {
                            Button(action: model.scan) {
                                HStack(spacing: 5) {
                                    Text(model.hasScanned ? "Scan Again" : "Scan Mac")
                                    Text(verbatim: "→")
                                }
                            }
                            .startAction()
                        }
                    }
                    .frame(width: 404, alignment: .leading)
                    .padding(.leading, 28)
                    .padding(.top, 24)
                    .padding(.bottom, 22)
                }
                .frame(height: 256)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                // 2. Full-bleed 3-column ruled stat strip
                HStack(spacing: 0) {
                    statColumn(
                        label: String(localized: "Last cleaned"),
                        value: history.batches.first.map { bytes($0.size) } ?? String(localized: "Not yet"),
                        detail: history.batches.first.map { $0.date.formatted(.dateTime.day().month().year()) } ?? String(localized: "No runs yet")
                    )
                    Rectangle().fill(rule).frame(width: 1)
                    statColumn(
                        label: String(localized: "Reclaimed total"),
                        value: bytes(history.total.bytes),
                        detail: history.batches.isEmpty ? String(localized: "Nothing moved yet") : String(localized: "\(history.batches.count) moves")
                    )
                    Rectangle().fill(rule).frame(width: 1)
                    statColumn(
                        label: String(localized: "Safety policy"),
                        value: String(localized: "Trash only"),
                        detail: String(localized: "Reversible in History"),
                        valueColor: Surface.ok(scheme)
                    )
                }
                .frame(height: 88)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                // 3. Full-bleed 2×2 ruled scan-scope grid
                scanScopeGrid
            }
        }
    }

    private func statColumn(label: String, value: String, detail: String, valueColor: Color? = nil) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        return VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(muted)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(value)
                    .font(.system(size: 22, weight: .heavy))
                    .tracking(-0.4)
                    .monospacedDigit()
                    .foregroundStyle(valueColor ?? ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var scanScopeGrid: some View {
        let rule = Surface.edge(scheme)
        let muted = Surface.muted(scheme)
        let ink = Surface.ink(scheme)

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("SCAN SCOPE · 4 CATEGORIES")
                    .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(ink)
                Spacer()
                Text("Preview before moving")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 11)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

            HStack(spacing: 0) {
                scopeCell(
                    icon: .dustBall,
                    title: String(localized: "System & App Caches"),
                    description: String(localized: "Browser, Xcode and app caches that rebuild safely on next launch."),
                    tag: String(localized: "Rebuilt automatically")
                )
                Rectangle().fill(rule).frame(width: 1)
                scopeCell(
                    icon: .toolbox,
                    title: String(localized: "Build & Dev Folders"),
                    description: String(localized: "DerivedData, SwiftPM caches and stale project build artifacts."),
                    tag: String(localized: "Rebuilt automatically")
                )
            }
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

            HStack(spacing: 0) {
                scopeCell(
                    icon: .box,
                    title: String(localized: "Removed App Leftovers"),
                    description: String(localized: "Support folders and preferences left behind by deleted apps."),
                    tag: String(localized: "Review first")
                )
                Rectangle().fill(rule).frame(width: 1)
                scopeCell(
                    icon: .parcel,
                    title: String(localized: "Installers & Old Sessions"),
                    description: String(localized: "Old disk images, package installers and aged AI coding sessions."),
                    tag: String(localized: "Review first")
                )
            }
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

            HStack {
                Text("System files and open apps are protected by default.")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
        }
    }

    private func scopeCell(icon: ArtObject, title: String, description: String, tag: String) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        return HStack(alignment: .top, spacing: 14) {
            PixelBadgeView(icon: icon)
                .frame(width: 24, height: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(ink)
                Text(description)
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(tag.uppercased())
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .tracking(0.5)
                    .foregroundStyle(muted)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Full-Bleed Scanning State (No Results Yet)

    private var scanningState: some View {
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let strongRule = Surface.strongEdge(scheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    WorkshopScene(piles: [], phase: .scanning, reserve: 468, paperOverride: paper)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            PixelBadgeView(icon: .dustBall)
                                .frame(width: 15, height: 15)
                            Text("CLEAN UP · SCANNING")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(muted)
                        }
                        Text(model.progress.label)
                            .font(.system(size: 24, weight: .heavy))
                            .tracking(-0.5)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                        HStack(spacing: 12) {
                            ScanProgressBar(progress: model.progress)
                                .frame(maxWidth: 280)
                            Button("Stop", action: model.cancel)
                                .ledgerButton()
                                .keyboardShortcut(.cancelAction)
                        }
                        Spacer(minLength: 10)
                        Text("Scanning only looks. Nothing moves to the Trash until you choose it.")
                            .font(.system(size: 12))
                            .foregroundStyle(muted)
                    }
                    .frame(width: 404, alignment: .leading)
                    .padding(.leading, 28)
                    .padding(.top, 24)
                    .padding(.bottom, 22)
                }
                .frame(height: 224)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                scanScopeGrid.opacity(0.6)
            }
        }
    }

    // MARK: - Results Chrome & List

    private var resultsStrip: some View {
        LedgerPageStrip(icon: .dustBall, title: String(localized: "Clean Up"), subtitle: subtitle) {
            HStack(spacing: 6) {
                LedgerSearchField(text: $filter.search, prompt: String(localized: "Search items"), width: 200)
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
                LedgerRefreshButton(
                    title: model.hasScanned ? String(localized: "Scan Again") : String(localized: "Scan Mac"),
                    isEnabled: !model.isScanning && !model.isMoving,
                    action: model.scan
                )
            }
        }
    }

    private var resultsSummaryBand: some View {
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let rule = Surface.edge(scheme)
        let phase: WorkshopScene.Phase = model.isMoving ? .moving : model.isScanning ? .scanning : .found

        return VStack(alignment: .leading, spacing: 0) {
            WorkshopScene(
                piles: scenePiles,
                phase: phase,
                reserve: 0,
                paperOverride: paper,
                tap: model.isMoving ? nil : { togglePile($0) }
            )
            .frame(height: 202)
            .overlay(alignment: .bottom) { Rectangle().fill(strongRule).frame(height: 1.5) }

            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(bytes(model.totalSize))
                            .figure(bytes(model.totalSize), size: .system(size: 28, weight: .heavy))
                            .foregroundStyle(ink)
                        Text("can be cleaned up. Pick whole groups here, or single items below.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(muted)
                            .lineLimit(1)
                    }
                    if model.isScanning {
                        HStack(spacing: 6) {
                            ScanProgressBar(progress: model.progress).frame(width: 160)
                            Text(model.progress.label).font(.system(size: 11.5)).foregroundStyle(muted).lineLimit(1)
                            Button("Stop", action: model.cancel).ledgerButton()
                        }
                        .padding(.top, 4)
                    }
                }
                Spacer(minLength: 8)
                selectMenu
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

            GroupChips(groups: piles, toggle: togglePile)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(strongRule).frame(height: 1.5) }
        }
    }

    private var scenePiles: [SceneItem] {
        let groups = piles
        let largest = max(groups.map(\.size).max() ?? 1, 1)
        return groups.map { group in
            SceneItem(
                id: group.id,
                title: group.title,
                detail: bytes(group.size),
                weight: Double(group.size) / Double(largest),
                selected: group.state == .all ? 1 : group.state == .some ? 0.5 : 0
            )
        }
    }

    private var list: some View {
        let managed = model.managed.filter(filter.matches)
        return List(selection: $focusedID) {
            ForEach(CleanCategory.allCases) { category in
                let items = filter.apply(to: model.items[category] ?? [])
                let isAgeShown = category == .aiSession && model.hasScanned && !filter.isSearching
                if !items.isEmpty || isAgeShown {
                    CleanSection(category: category, items: items, selection: $model.selection, isSearching: filter.isSearching,
                                 openApps: model.openApps, quit: { app in Task { await model.quit(app) } }, protect: model.protect, preview: { previewed = $0 }) {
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
            if filter.isSearching, managed.isEmpty, !model.items.values.joined().contains(where: filter.matches) { ContentUnavailableView.search(text: filter.search) }
        }
        // Moved items leave the list one row at a time instead of vanishing.
        .motion(Motion.settle, value: model.items.values.reduce(0) { $0 + $1.count })
        .focused($isListFocused)
        // Only while the list has focus, so ⌘A still selects text in the search field.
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
    }

    /// One line for the empty page: an invitation, all tidy, or what was just carried off.
    private var startVerse: String {
        if let result = model.result, !result.moved.isEmpty {
            return String(localized: "Done. \(bytes(result.movedSize)) went to the Trash.")
        }
        return model.hasScanned ? String(localized: "All tidy. Nothing to clean up.")
            : String(localized: "Clutter gathers where no one looks.")
    }

    private var selectMenu: some View {
        LedgerMenuButton(title: String(localized: "Select")) {
            Button("Recommended") { model.select(CleanCategory.allCases.filter(\.isRebuildable), matching: filter) }
            Button("All Shown", action: selectShown)
            Button("None") { model.selection = [] }
        }
        .help("Recommended selects only caches that apps and tools create again")
    }

    /// One group per category shown, with what can be selected in it.
    private var piles: [GroupChips.Group] {
        CleanCategory.allCases.compactMap { category in
            let shown = filter.apply(to: model.items[category] ?? [])
            guard !shown.isEmpty else { return nil }
            return GroupChips.Group(id: "\(category)", title: category.title, size: shown.reduce(0) { $0 + $1.size },
                              state: GroupSelection(of: selectable(in: category), in: model.selection))
        }
    }

    /// Items of a group that are shown and not held by an open app.
    private func selectable(in category: CleanCategory) -> [CleanItem.ID] {
        filter.apply(to: model.items[category] ?? []).filter { model.openApps.owner(of: $0) == nil }.map(\.id)
    }

    private func togglePile(_ id: GroupChips.Group.ID) {
        guard let category = CleanCategory.allCases.first(where: { "\($0)" == id }) else { return }
        model.selection = GroupSelection.toggling(selectable(in: category), in: model.selection)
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
        return model.hasScanned || !model.items.isEmpty ? String(localized: "Found \(bytes(model.totalSize))") : String(localized: "Not scanned yet")
    }
}
