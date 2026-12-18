// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import QuickLook
import SwiftUI
import TidyArt
import TidyCore

struct CleanView: View {
    @Environment(HistoryStore.self) private var history
    @Bindable var model: CleanModel
    @State private var filter = CleanFilter()
    @State private var focusedID: CleanItem.ID?
    @State private var previewed: URL?
    @FocusState private var isListFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if let result = model.result {
                RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20).transition(.rise)
            }
            ForEach(model.warnings, id: \.self) { ErrorBanner(message: $0).padding([.horizontal, .top], 20) }
            AccessNotice(message: String(localized: "macOS limits what MacTidy can see, so some caches may be missing from the results."))
                .padding([.horizontal, .top], 20)
            if model.isMoleMissing { MissingMoleNotice().padding([.horizontal, .top], 20) }
            if let skipped = model.skipped { SkippedNotice(title: skipped.title, undo: model.undoSkip).padding([.horizontal, .top], 20) }
            if model.isScanning && !model.hasResults {
                // The workshop before the first find: Roly searches an empty floor.
                StartPanel(title: model.progress.label) {
                    WorkshopScene(piles: [], phase: .scanning).frame(maxWidth: 620).frame(height: 200).sceneSurface()
                } actions: {
                    HStack(spacing: 10) {
                        ScanProgressBar(progress: model.progress).frame(width: 260)
                        Button("Stop", action: model.cancel)
                    }
                } note: {
                    EmptyView()
                }
            } else if !model.hasResults {
                StartPanel(title: startVerse,
                           detail: model.hasScanned ? nil : String(localized: "Caches, build folders, installer files, data from removed apps and old AI sessions. Scanning only looks. Nothing moves to the Trash until you select it.")) {
                    startArt
                } actions: {
                    Button(model.hasScanned ? "Scan Again" : "Scan Mac", action: model.scan).startAction()
                } note: {
                    MovedSoFar()
                }
            } else {
                workshop
                GroupChips(groups: piles, toggle: togglePile)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                if model.isScanning {
                    HStack(spacing: 8) {
                        ScanProgressBar(progress: model.progress).frame(width: 160)
                        Text(model.progress.label).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        Button("Stop", action: model.cancel)
                    }
                    .padding([.horizontal, .top], 20)
                }
                if hiddenCount > 0 {
                    Text("\(hiddenCount) selected items are hidden by the search.")
                        .font(.callout).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .top], 20)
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
        .navigationSubtitle(subtitle)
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
        .searchable(text: $filter.search, prompt: "Search items")
        .toolbar {
            Button("Copy List", systemImage: "doc.on.doc", action: copyList).disabled(model.items.isEmpty)
                .help("Copy the selected items, or all shown when none is selected, as a Markdown table")
            Picker("Sort", selection: $filter.order) {
                Text("Size").tag(CleanFilter.Order.size)
                Text("Name").tag(CleanFilter.Order.name)
            }
            .help("Change the order inside each group")
        }
    }

    /// One line for the empty page: an invitation, all tidy, or what was just carried off.
    private var startVerse: String {
        if let result = model.result, !result.moved.isEmpty {
            return String(localized: "Done. \(bytes(result.movedSize)) went to the Trash.")
        }
        return model.hasScanned ? String(localized: "All tidy. Nothing to clean up.")
            : String(localized: "Clutter gathers where no one looks.")
    }

    /// Before a scan the workshop waits; after a clean the floor is clear and the bin full;
    /// when nothing was found Roly sleeps.
    private var startArt: some View {
        let phase: WorkshopScene.Phase = if let result = model.result, !result.moved.isEmpty { .done }
            else if model.hasScanned { .empty } else { .idle }
        return WorkshopScene(piles: [], phase: phase).frame(maxWidth: 620).frame(height: 200).sceneSurface()
    }

    private var selectMenu: some View {
        Menu("Select") {
            Button("Recommended") { model.select(CleanCategory.allCases.filter(\.isRebuildable), matching: filter) }
            Button("All Shown", action: selectShown)
            Button("None") { model.selection = [] }
        }
        .fixedSize()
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

    /// The workshop: one heap per group, sized by its real bytes. Click a heap to pick the group.
    private var workshop: some View {
        let tap: ((String) -> Void)? = model.isMoving ? nil : { togglePile($0) }
        let phase: WorkshopScene.Phase = model.isMoving ? .moving : model.isScanning ? .scanning : .found
        return ZStack(alignment: .topLeading) {
            WorkshopScene(piles: scenePiles, phase: phase, reserve: 245, tap: tap)
            VStack(alignment: .leading, spacing: 4) {
                Text(bytes(model.totalSize)).figure(bytes(model.totalSize), size: .system(size: 40))
                Text("can be cleaned up. Pick whole groups here, or single items below.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                selectMenu.padding(.top, 6)
            }
            .frame(width: 215, alignment: .leading)
            .padding(.leading, 22)
            .padding(.top, 22)
        }
        .frame(height: 220)
        .sceneSurface()
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    /// The groups as heaps in the workshop, each weighed against the largest.
    private var scenePiles: [SceneItem] {
        let groups = piles, largest = max(groups.map(\.size).max() ?? 1, 1)
        return groups.map { group in
            SceneItem(id: group.id, title: group.title, detail: bytes(group.size), weight: Double(group.size) / Double(largest),
                      selected: group.state == .all ? 1 : group.state == .some ? 0.5 : 0)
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
