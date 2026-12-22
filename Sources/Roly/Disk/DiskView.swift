// SPDX-License-Identifier: GPL-3.0-or-later
import QuickLook
import SwiftUI
import RolyArt
import RolyCore

enum DiskLayout: String { case map, list, files }

struct DiskView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    let model: DiskModel
    @AppStorage("diskLayout") private var layout = DiskLayout.map
    @State private var pending: DiskReport.Entry?
    @State private var previewed: URL?
    @State private var isReviewing = false
    @State private var usage: [String: Date] = [:]
    @State private var hoveredStratum: Int?
    /// Shows only large files of this kind.
    @State private var kind: FileKind?
    @AppStorage("largeFilesByAge") private var groupsByAge = false

    private static let mineralSwatches: [Color] = [
        Color(.sRGB, red: 0.11, green: 0.24, blue: 0.27, opacity: 1),
        Color(.sRGB, red: 0.18, green: 0.36, blue: 0.39, opacity: 1),
        Color(.sRGB, red: 0.32, green: 0.50, blue: 0.53, opacity: 1),
        Color(.sRGB, red: 0.48, green: 0.64, blue: 0.65, opacity: 1),
        Color(.sRGB, red: 0.64, green: 0.75, blue: 0.73, opacity: 1),
        Color(.sRGB, red: 0.76, green: 0.81, blue: 0.77, opacity: 1),
    ]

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
                    CottonCenoteStage(usedFraction: usedFraction, drillDepth: max(0, model.trail.count - 1))
                }
            } else if let report = model.report {
                let sheetMode: CottonSheetMode = (layout == .map) ? .split : .expandedTable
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
                        }
                    }
                } wideStage: {
                    CottonCenoteStage(
                        usedFraction: usedFraction,
                        drillDepth: max(0, model.trail.count - 1),
                        highlightedStratum: hoveredStratum
                    ) {
                        if let topDir = model.entries.sorted(by: { $0.size > $1.size }).first(where: \.isDir) {
                            model.open(topDir)
                        }
                    }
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
        if let result = model.result { RemovalSummary(result: result, dismiss: model.dismissResult).padding([.horizontal, .top], 20) }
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
            HStack(spacing: 6) {
                LedgerSegmentedControl(
                    selection: $layout,
                    options: [
                        .init(value: .map, label: String(localized: "Map"), symbol: "circle.dashed"),
                        .init(value: .list, label: String(localized: "List"), symbol: "list.bullet"),
                        .init(value: .files, label: String(localized: "Large Files"), symbol: "doc.text.magnifyingglass"),
                    ]
                )
                .accessibilityLabel("View as")
                .help("View as a map, a list or the largest files")

                if layout != .map {
                    Button("Choose Folder…", systemImage: "folder", action: model.chooseFolder)
                        .ledgerButton()
                        .help("Choose another folder to scan (⌘O)")
                        .keyboardShortcut("o")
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
        case .map:
            cenoteStrataLedger(report: report)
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

    /// Swiss mineral-dot strata index matching `gallery_2_disk_cenote_well.jpg`, driving the live 7-layer cenote ring.
    private func cenoteStrataLedger(report: DiskReport) -> some View {
        let sorted = model.entries.sorted { $0.size > $1.size }
        return DiskEntryList(model: model, entries: sorted, scrollTarget: model.scrollTarget, pending: $pending, previewed: $previewed) { entry in
            let rank = sorted.firstIndex(where: { $0.path == entry.path }) ?? 5
            let swatch = Self.mineralSwatches[min(rank, Self.mineralSwatches.count - 1)]
            HStack(spacing: 10) {
                Circle()
                    .fill(swatch)
                    .frame(width: 9, height: 9)
                DiskRow(entry: entry, total: report.totalSize, growth: model.growth?.changes[entry.path], compact: true) {
                    model.open(entry)
                }
            }
            .onHover { inside in
                if inside {
                    hoveredStratum = min(rank, 6)
                } else if hoveredStratum == min(rank, 6) {
                    hoveredStratum = nil
                }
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

    private var subtitle: String? {
        guard let report = model.report else { return nil }
        return "\(model.entries.count) · \(bytes(report.totalSize))"
    }
}
