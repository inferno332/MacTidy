// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// What a paper map shows.
enum MapSubject: CaseIterable, Hashable {
    case memory, cpu, disk

    var title: String {
        switch self {
        case .memory: String(localized: "Memory")
        case .cpu: "CPU"
        case .disk: String(localized: "Disk")
        }
    }
}

/// Chooses what the map shows, with the total beside it.
struct MapHeader: View {
    @Binding var subject: MapSubject
    let subjects: [MapSubject]
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 8) {
            LedgerSegmentedControl(selection: $subject, options: subjects.map { ($0, $0.title) })
            Spacer(minLength: 0)
            Text(verbatim: total)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Surface.muted(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var total: String {
        guard let metrics = live.metrics else { return "" }
        switch subject {
        case .memory: return metrics.memory.map { "\(shortMemory($0.used)) / \(shortMemory($0.total))" } ?? ""
        case .cpu: return metrics.cpuPercent.map {
            // One full core is 100% in the list and on the map, so the total is told in cores.
            let cores = ProcessInfo.processInfo.processorCount
            let busy = ($0 / 100 * Double(cores)).formatted(.number.precision(.fractionLength(1)))
            return String(localized: "\(busy) of \(cores) cores")
        } ?? ""
        case .disk: return metrics.disk.map { "\(capacityBytes($0.used)) / \(capacityBytes($0.total))" } ?? ""
        }
    }
}

/// The startup disk by what can be done about it. Each piece leads to its page.
struct StorageMap: View {
    let clean: CleanModel
    let appsSize: Int64
    let focus: MapFocus
    let open: (Page) -> Void
    @AppStorage(CleanModel.lastReadyBytesKey) private var lastReadyBytes = 0
    @AppStorage(CleanModel.lastReviewBytesKey) private var lastReviewBytes = 0
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PaperPieces(pieces: pieces, focus: focus, rolyOn: "files") { id in
            switch id {
            case "apps": open(.apps)
            case "ready", "review": open(.clean)
            default: open(.disk)
            }
        } actions: { _ in EmptyView() }
    }

    private var pieces: [MapPiece] {
        guard let disk = live.metrics?.disk else { return [] }
        let ready = clean.hasScanned ? clean.readySize : Int64(lastReadyBytes)
        let review = clean.hasScanned ? clean.inUseSize + clean.reviewSize : Int64(lastReviewBytes)
        let files = max(disk.used - appsSize - ready - review, 0)
        func piece(_ id: String, _ title: String, _ size: Int64, _ color: Int?, _ help: String) -> MapPiece {
            MapPiece(id: id, title: title, detail: bytes(size), share: DiskShare.percentText(size, of: disk.total), weight: Double(size),
                     color: color.map { CottonCenoteStage.mineralColor(rank: $0, dark: scheme == .dark) }, help: help, canOpen: color != nil)
        }
        return [
            piece("files", String(localized: "Files and macOS"), files, 2, String(localized: "Open Disk to see which folders are large")),
            piece("free", String(localized: "Free"), disk.free, nil, String(localized: "Free space on this disk")),
            piece("apps", String(localized: "Apps"), appsSize, 0, String(localized: "Open Apps to see each one")),
            piece("review", String(localized: "To review"), review, 5, String(localized: "Open Clean Up to look through it")),
            piece("ready", String(localized: "Safe to clean"), ready, 3, String(localized: "Open Clean Up to select it")),
        ].sorted { $0.weight > $1.weight }
    }
}
