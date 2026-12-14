// SPDX-License-Identifier: GPL-3.0-or-later
import QuickLook
import SwiftUI
import TidyCore

struct CleanView: View {
    @Environment(HistoryStore.self) private var history
    @Bindable var model: CleanModel
    @State private var filter = CleanFilter()
    @State private var focusedID: CleanItem.ID?
    @State private var previewed: URL?

    var body: some View {
        VStack(spacing: 0) {
            if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20) }
            ForEach(model.warnings, id: \.self) { ErrorBanner(message: $0).padding([.horizontal, .top], 20) }
            if model.isScanning && model.items.isEmpty {
                PageProgress(page: .clean, message: model.phase, cancel: model.cancel)
            } else if model.items.isEmpty {
                PageStart(page: .clean, title: model.hasScanned ? String(localized: "Nothing to clean up") : String(localized: "Find files you can clean up"),
                          message: String(localized: "Caches, build folders, installer files, data from removed apps and old AI sessions. Scanning only looks. Nothing moves to the Trash until you select it.")) {
                    Button("Scan Mac", action: model.scan).buttonStyle(.borderedProminent)
                }
            } else {
                PageHero(page: .clean, title: bytes(model.totalSize), message: String(localized: "can be cleaned up. Nothing is selected for you.")) {
                    if !model.selection.isEmpty { Button("Deselect All") { model.selection = [] } }
                    Button("Select Rebuildable") { model.selectRebuildable(matching: filter) }
                        .help("Select caches that apps and tools create again when needed")
                } content: {
                    SegmentBar(segments: CleanCategory.allCases.map { category in
                        .init(name: category.title, value: model.size(of: category), color: category.color)
                    })
                }
                .padding([.horizontal, .top], 20)
                if model.isScanning {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(model.phase).foregroundStyle(.secondary)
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
                            : String(localized: "Move the selected items to the Trash, including \(hiddenCount) hidden by the search?")) {
                    await model.moveSelected(using: history)
                }
            }
        }
        .navigationSubtitle(subtitle)
        .refreshCommand(model.hasScanned ? String(localized: "Scan Again") : String(localized: "Scan Mac"), isEnabled: !model.isScanning && !model.isMoving, run: model.scan)
    }

    private var list: some View {
        List(selection: $focusedID) {
            ForEach(CleanCategory.allCases) { category in
                let items = filter.apply(to: model.items[category] ?? [])
                if !items.isEmpty {
                    CleanSection(category: category, items: items, selection: $model.selection, isSearching: filter.isSearching,
                                 protect: model.protect) { previewed = $0 }
                }
            }
        }
        .overlay {
            if !model.items.values.joined().contains(where: filter.matches) { ContentUnavailableView.search(text: filter.search) }
        }
        .onKeyPress(.space) {
            guard let url = model.items.values.joined().first(where: { $0.id == focusedID })?.previewURL else { return .ignored }
            previewed = previewed == nil ? url : nil
            return .handled
        }
        .quickLookPreview($previewed)
        .searchable(text: $filter.search, prompt: "Search items")
        .toolbar {
            Picker("Sort", selection: $filter.order) {
                Text("Size").tag(CleanFilter.Order.size)
                Text("Name").tag(CleanFilter.Order.name)
            }
            .help("Change the order inside each group")
        }
    }

    private var hiddenCount: Int { model.selected.count { !filter.matches($0) } }

    private var subtitle: String {
        if model.isScanning { return String(localized: "Scanning…") }
        return model.hasScanned || !model.items.isEmpty ? String(localized: "Found \(bytes(model.totalSize))") : String(localized: "Not scanned yet")
    }
}
