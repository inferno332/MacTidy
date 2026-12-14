// SPDX-License-Identifier: GPL-3.0-or-later
import QuickLook
import SwiftUI
import TidyCore

struct DiskView: View {
    @Environment(HistoryStore.self) private var history
    let model: DiskModel
    @AppStorage("diskShowsMap") private var showsMap = true
    @State private var pending: DiskReport.Entry?
    @State private var selectedPath: String?
    @State private var previewed: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let error = model.error { ErrorBanner(message: error).padding([.horizontal, .top], 20) }
            if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20) }
            if model.isScanning {
                PageProgress(page: .disk, message: scanning, cancel: model.cancel)
            } else if let report = model.report {
                DiskSummary(report: report, trail: model.trail, open: model.go)
                if showsMap {
                    TreemapView(entries: model.entries, open: model.open, trash: { pending = $0 }, preview: preview)
                        .padding([.horizontal, .bottom], 20)
                } else {
                    List(selection: $selectedPath) {
                        ForEach(model.entries) { entry in
                            DiskRow(entry: entry, total: report.totalSize, growth: model.growth[entry.path]) { model.open(entry) }
                                .tag(entry.path)
                        }
                    }
                    .contextMenu(forSelectionType: String.self) { paths in
                        if let entry = entry(in: paths) {
                            DiskEntryMenu(entry: entry, open: { model.open(entry) }, trash: { pending = entry }, preview: { preview(entry) })
                        }
                    } primaryAction: { paths in
                        if let entry = entry(in: paths), entry.isDir { model.open(entry) }
                    }
                    .focusedSceneValue(\.trash, PageCommand(title: String(localized: "Move to Trash…"), isEnabled: selectedEntry != nil) {
                        pending = selectedEntry
                    })
                    .onKeyPress(.space) {
                        guard let entry = selectedEntry, !entry.isDir else { return .ignored }
                        previewed = previewed == nil ? URL(filePath: entry.path) : nil
                        return .handled
                    }
                }
            } else {
                DiskStart(model: model)
            }
        }
        .disabled(model.isMoving)
        .quickLookPreview($previewed)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Back", systemImage: "chevron.backward", action: model.back)
                    .help("Go to the previous folder (⌘[)")
                    .keyboardShortcut("[")
                    .disabled(model.trail.count < 2)
            }
            ToolbarItemGroup {
                Picker("View as", selection: $showsMap) {
                    Image(systemName: "square.grid.2x2").accessibilityLabel("Map").tag(true)
                    Image(systemName: "list.bullet").accessibilityLabel("List").tag(false)
                }
                .pickerStyle(.segmented)
                .help("View as a map or a list")
                Button("Choose Folder…", systemImage: "folder", action: model.chooseFolder)
                    .help("Choose another folder to scan (⌘O)")
                    .keyboardShortcut("o")
            }
        }
        .navigationSubtitle(subtitle)
        .refreshCommand(String(localized: "Scan Again"), isEnabled: !model.trail.isEmpty && !model.isScanning, run: model.rescan)
        .confirmationDialog(
            question, isPresented: $pending.isPresent, presenting: pending
        ) { entry in
            Button("Move to Trash", role: .destructive) { Task { await model.trash(entry, using: history) } }
            Button("Cancel", role: .cancel) {}
        } message: { entry in
            Text("\(bytes(entry.size)) at \(entry.path)")
        }
    }

    private var scanning: String {
        let name = model.trail.last?.lastPathComponent ?? ""
        return String(localized: "Scanning \(name)…")
    }

    private var question: String {
        let name = pending?.name ?? ""
        return String(localized: "Move “\(name)” to the Trash?")
    }

    private var subtitle: String {
        guard let folder = model.trail.last else { return String(localized: "Not scanned yet") }
        return model.isScanning ? scanning : folder.lastPathComponent
    }

    private var selectedEntry: DiskReport.Entry? { selectedPath.flatMap { entry(in: [$0]) } }
    private func preview(_ entry: DiskReport.Entry) { previewed = URL(filePath: entry.path) }

    private func entry(in paths: Set<String>) -> DiskReport.Entry? {
        model.entries.first { paths.contains($0.path) }
    }
}
