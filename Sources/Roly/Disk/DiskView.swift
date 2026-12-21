// SPDX-License-Identifier: GPL-3.0-or-later
import QuickLook
import SwiftUI
import RolyArt
import RolyCore

enum DiskLayout: String { case map, list, files }

struct DiskView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    let model: DiskModel
    @AppStorage("diskLayout") private var layout = DiskLayout.map
    @State private var pending: DiskReport.Entry?
    @State private var previewed: URL?
    @State private var isReviewing = false
    @State private var usage: [String: Date] = [:]
    /// Shows only large files of this kind.
    @State private var kind: FileKind?
    @AppStorage("largeFilesByAge") private var groupsByAge = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.isScanning || model.report != nil {
                topStrip
            }
            if let error = model.error { ErrorBanner(message: error).padding([.horizontal, .top], 20) }
            if model.isMoleMissing && model.report == nil { MissingMoleNotice(forDisk: true).padding([.horizontal, .top], 20) }
            if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20) }
            if model.isScanning {
                PageProgress(message: scanning, cancel: model.cancel)
            } else if let report = model.report {
                DiskSummary(report: report, trail: model.trail, growth: model.growth, open: model.go)
                if !model.entries.isEmpty { Warehouse(model: model) }
                content(report)
                let moving = model.selection.toMove
                if !moving.isEmpty {
                    TrashBar(count: moving.count, size: model.selection.size, isWorking: model.isMoving,
                             question: String(localized: "Move \(moving.count) items to the Trash?"),
                             review: { isReviewing = true }) {
                        await model.trash(moving, using: history)
                    }
                }
            } else {
                DiskStart(model: model)
            }
        }
        .disabled(model.isMoving)
        .modifier(DiskSwipe(model: model))
        .onAppear(perform: model.checkMole)
        .quickLookPreview($previewed)
        .sheet(isPresented: $isReviewing) { DiskReview(model: model) }
        .refreshCommand(String(localized: "Scan Again"), isEnabled: !model.trail.isEmpty && !model.isScanning, run: model.rescan)
        .confirmationDialog(
            question, isPresented: $pending.isPresent, presenting: pending
        ) { entry in
            Button("Move to Trash", role: .destructive) { Task { await model.trash([entry], using: history) } }
            Button("Cancel", role: .cancel) {}
        } message: { entry in
            Text("\(bytes(entry.size)) at \(entry.path)")
        }
    }

    private var topStrip: some View {
        LedgerPageStrip {
            HStack(spacing: 8) {
                let navShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                HStack(spacing: 0) {
                    navButton("Back", symbol: "chevron.backward", action: model.back)
                        .help("Go to the previous folder (⌘[)").keyboardShortcut("[").disabled(!model.canGoBack)
                    Rectangle().fill(Surface.edge(scheme)).frame(width: 1, height: 14)
                    navButton("Forward", symbol: "chevron.forward", action: model.forward)
                        .help("Go to the next folder (⌘])").keyboardShortcut("]").disabled(!model.canGoForward)
                    Rectangle().fill(Surface.edge(scheme)).frame(width: 1, height: 14)
                    navButton("Up", symbol: "chevron.up", action: model.up)
                        .help("Go to the folder that holds this one (⌘↑)").keyboardShortcut(.upArrow).disabled(!model.canGoBack)
                }
                .background(Surface.card(scheme), in: navShape)
                .overlay { navShape.strokeBorder(Surface.strongEdge(scheme).opacity(0.42), lineWidth: 1) }

                LedgerPageStripTitle(icon: .drawer, title: String(localized: "Disk Usage"), subtitle: subtitle)
            }
        } trailing: {
            HStack(spacing: 8) {
                LedgerSegmentedControl(
                    selection: $layout,
                    options: [
                        .init(value: .map, label: String(localized: "Map"), symbol: "square.grid.2x2"),
                        .init(value: .list, label: String(localized: "List"), symbol: "list.bullet"),
                        .init(value: .files, label: String(localized: "Large Files"), symbol: "doc.text.magnifyingglass"),
                    ]
                )
                .accessibilityLabel("View as")
                .help("View as a map, a list or the largest files")

                Button("Choose Folder…", systemImage: "folder", action: model.chooseFolder)
                    .ledgerButton()
                    .help("Choose another folder to scan (⌘O)")
                    .keyboardShortcut("o")

                LedgerRefreshButton(
                    title: String(localized: "Scan Again"),
                    isEnabled: !model.trail.isEmpty && !model.isScanning,
                    action: model.rescan
                )
            }
        }
    }

    private func navButton(_ label: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 26, height: 24)
        }
        .ledgerGhostButton(compact: true)
        .accessibilityLabel(label)
    }

    @ViewBuilder private func content(_ report: DiskReport) -> some View {
        switch layout {
        case .map:
            TreemapView(entries: model.entries, total: report.totalSize, growth: model.growth?.changes ?? [:], selected: model.selection.paths, open: model.open, trash: { pending = $0 },
                        preview: { previewed = URL(filePath: $0.path) }, toggle: model.toggle, showList: { layout = .list })
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
        case .list:
            DiskEntryList(model: model, entries: model.entries, scrollTarget: model.scrollTarget, pending: $pending, previewed: $previewed) { entry in
                DiskRow(entry: entry, total: report.totalSize, growth: model.growth?.changes[entry.path]) { model.open(entry) }
            }
        case .files:
            let all = report.largeFilesBySize
            let files = kind.map { kind in all.filter { FileKind(path: $0.path) == kind } } ?? all
            FileKindFilter(files: all, chosen: $kind, groupsByAge: $groupsByAge)
            DiskEntryList(model: model, entries: files, sections: groupsByAge ? ages(of: files) : [], scrollTarget: nil, pending: $pending, previewed: $previewed) { entry in
                LargeFileRow(entry: entry, lastUsed: usage[entry.path])
            }
            .overlay { if files.isEmpty { ContentUnavailableView("No large files", systemImage: "doc") } }
            .task(id: report.path) {
                kind = nil
                usage = Dictionary(uniqueKeysWithValues: all.compactMap { file in
                    FileUsage.lastUsed(of: URL(filePath: file.path)).map { (file.path, $0) }
                })
            }
        }
    }

    private func ages(of files: [DiskReport.Entry]) -> [DiskEntryList<LargeFileRow>.Heading] {
        FileAge.group(files, lastUsed: usage).map { age, files in
            .init(title: "\(age.title), \(bytes(files.reduce(0) { $0 + $1.size }))", entries: files)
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
}
