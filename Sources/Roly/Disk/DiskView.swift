// SPDX-License-Identifier: GPL-3.0-or-later
import QuickLook
import SwiftUI
import RolyArt
import RolyCore

enum DiskLayout: String { case list, files }

struct DiskView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false
    let model: DiskModel
    @AppStorage("diskLayout") private var layout = DiskLayout.list
    @State private var pending: DiskReport.Entry?
    @State private var previewed: URL?
    @State private var isReviewing = false
    @State private var usage: [String: Date] = [:]
    @State private var hoveredPath: String?
    /// Shows only large files of this kind.
    @State private var kind: FileKind?
    @AppStorage("largeFilesByAge") private var groupsByAge = false
    @AppStorage("diskSheetExpanded") private var isTableExpanded = false

    var body: some View {
        Group {
            if model.isScanning {
                SlidingCottonSheet(mode: .split) {
                    VStack(alignment: .leading, spacing: 0) {
                        topStrip
                        notices
                        PageProgress(message: scanning, cancel: model.cancel)
                    }
                } wideStage: {
                    CottonCenoteStage(
                        usedFraction: usedFraction,
                        isScanning: true
                    )
                }
            } else if let report = model.report {
                let sheetMode: CottonSheetMode = isTableExpanded ? .expandedTable : .split
                SlidingCottonSheet(mode: sheetMode) {
                    VStack(alignment: .leading, spacing: 0) {
                        topStrip
                        notices
                        DiskSummary(report: report, trail: model.trail, growth: model.growth, open: model.go)
                        content(report)
                        let moving = model.selection.toMove
                        if !moving.isEmpty {
                            TrashBar(
                                count: moving.count,
                                size: model.selection.size,
                                isWorking: model.isMoving,
                                question: String(localized: "Move \(moving.count) items to the Trash?"),
                                review: { isReviewing = true }
                            ) {
                                await model.trash(moving, using: history)
                            }
                            .transition(.bottomBar)
                        }
                    }
                    .motion(Motion.settle, value: model.selection.toMove.isEmpty)
                    .motion(Motion.settle, value: model.result == nil)
                } wideStage: {
                    DiskPaperStage { map(report, showsRoly: true) }
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    notices
                    DiskStart(model: model)
                }
            }
        }
        .disabled(model.isMoving)
        .modifier(DiskSwipe(model: model))
        .onAppear(perform: model.checkMole)
        // Neither tells the tile or label under the pointer that the pointer left.
        .onDisappear { hoveredPath = nil }
        .onChange(of: model.report?.path) { hoveredPath = nil }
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

    private var usedFraction: Double {
        (live.metrics?.disk?.percent ?? 55) / 100.0
    }

    @ViewBuilder private var notices: some View {
        if let error = model.error { ErrorBanner(message: error).padding([.horizontal, .top], 20) }
        if model.isMoleMissing && model.report == nil { MissingMoleNotice(forDisk: true).padding([.horizontal, .top], 20) }
        if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20).transition(.rise) }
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

                if isTableExpanded && !model.isScanning {
                    LedgerPageStripTitle(icon: .drawer, title: String(localized: "Disk Usage"), subtitle: subtitle)
                }
            }
        } trailing: {
            HStack(spacing: 6) {
                LedgerSegmentedControl(
                    selection: $layout,
                    options: [
                        .init(value: .list, label: String(localized: "Everything"), symbol: "list.bullet"),
                        .init(value: .files, label: String(localized: "Large Files"), symbol: "doc.text.magnifyingglass"),
                    ]
                )
                .accessibilityLabel("View as")
                .help("List everything in this folder, or the largest files at any depth")

                if isTableExpanded {
                    Button("Choose Folder…", systemImage: "folder", action: model.chooseFolder)
                        .ledgerButton()
                        .help("Choose another folder to scan (⌘O)")
                        .keyboardShortcut("o")
                } else {
                    Button("Choose Folder…", systemImage: "folder", action: model.chooseFolder)
                        .labelStyle(.iconOnly)
                        .ledgerGhostButton(compact: true)
                        .help("Choose another folder to scan (⌘O)")
                        .keyboardShortcut("o")
                }

                if model.report != nil {
                    CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                }

                LedgerRefreshButton(
                    title: String(localized: "Scan Again"),
                    isEnabled: !model.trail.isEmpty && !model.isScanning,
                    action: model.rescan
                )
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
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
        case .list:
            // Without room beside the list the map has its place above it.
            if hidesArtwork || isTableExpanded {
                map(report, showsRoly: false)
                    .frame(height: 240)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            let ranks = Dictionary(model.entries.enumerated().map { ($0.element.path, $0.offset) }) { first, _ in first }
            DiskEntryList(model: model, entries: model.entries, highlighted: hoveredPath, scrollTarget: model.scrollTarget, pending: $pending, previewed: $previewed) { entry in
                DiskRow(entry: entry, total: report.totalSize, growth: model.growth?.changes[entry.path],
                        color: DiskPaperMap.color(of: entry, rank: ranks[entry.path] ?? 0, scheme), compact: !isTableExpanded) {
                    hoveredPath = nil
                    model.open(entry)
                }
                .padding(.leading, 16)
                .onHover { inside in
                    if inside {
                        hoveredPath = entry.path
                    } else if hoveredPath == entry.path {
                        hoveredPath = nil
                    }
                }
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
                usage = Dictionary(all.compactMap { file in
                    FileUsage.lastUsed(of: URL(filePath: file.path)).map { (file.path, $0) }
                }) { first, _ in first }
            }
        }
    }

    private func map(_ report: DiskReport, showsRoly: Bool) -> some View {
        DiskPaperMap(model: model, report: report, showsRoly: showsRoly, highlighted: $hoveredPath,
                     trash: { pending = $0 }, preview: { previewed = URL(filePath: $0.path) })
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

    private var subtitle: String? {
        guard let report = model.report else { return nil }
        return "\(model.entries.count) · \(bytes(report.totalSize))"
    }
}
