// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import RolyCore

@MainActor @Observable
final class DiskModel {
    private var nav: FolderTrail?
    private(set) var report: DiskReport?
    private(set) var entries: [DiskReport.Entry] = []
    /// How this folder changed since its baseline scan. Nil when there is none to compare with.
    private(set) var growth: ScanGrowth?
    private(set) var error: String?
    private(set) var isScanning = false
    private(set) var isMoleMissing = false
    private(set) var isMoving = false
    private(set) var result: RemovalResult?
    /// What the user picked, across folders. Nothing is picked until they do it.
    private(set) var selection = DiskSelection()
    private var task: Task<Void, Never>?
    /// Folders already scanned, so going back does not scan again. Emptied by every change.
    @ObservationIgnored private var scanned: [String: (report: DiskReport, growth: ScanGrowth?)] = [:]
    /// What was on screen before the scan that runs, for when it is cancelled or fails.
    private typealias Shown = (nav: FolderTrail, scanned: [String: (report: DiskReport, growth: ScanGrowth?)])
    @ObservationIgnored private var before: Shown?
    private let snapshots = JSONStore<ScanHistory>(name: "scans.json")
    private(set) var recent = RecentFolders(UserDefaults.standard.stringArray(forKey: "recentDiskFolders") ?? [])

    /// True when the last move went into a folder, false when it came back out.
    private(set) var isGoingDeeper = true

    var trail: [URL] { nav?.folders ?? [] }
    var canGoBack: Bool { nav?.canGoBack ?? false }
    var canGoForward: Bool { nav?.canGoForward ?? false }
    /// What was open inside each folder when it was left, so coming back scrolls to it.
    @ObservationIgnored private var lastOpened: [String: String] = [:]
    var scrollTarget: String? { nav.flatMap { lastOpened[$0.current.path] } }

    func checkMole() {
        Task { [weak self] in
            let missing = await Task.detached(priority: .utility) { !MoleCLI.isInstalled }.value
            guard let self else { return }
            if self.isMoleMissing != missing { self.isMoleMissing = missing }
        }
    }

    func start(at folder: URL) {
        remember()
        nav = FolderTrail(root: folder)
        scanned = [:]
        lastOpened = [:]
        recent.record(folder.path)
        UserDefaults.standard.set(recent.paths, forKey: "recentDiskFolders")
        scan()
    }

    func open(_ entry: DiskReport.Entry) { move { $0.open(URL(filePath: entry.path)) } }
    func go(to index: Int) { move { $0.go(to: index) } }
    func back() { move { $0.back() } }
    func forward() { move { $0.forward() } }
    func up() { move { $0.up() } }

    private func move(_ change: (inout FolderTrail) -> Void) {
        guard var next = nav else { return }
        for (parent, child) in zip(next.folders, next.folders.dropFirst()) { lastOpened[parent.path] = child.path }
        change(&next)
        guard let old = nav, next != old else { return }
        remember()
        isGoingDeeper = next.folders.count > old.folders.count
        nav = next
        scan()
    }

    func cancel() {
        task?.cancel()
        isScanning = false
        returnToBefore()
    }

    /// A scan that follows another unfinished one keeps the last folder that was shown.
    private func remember() {
        if let nav, report != nil { before = (nav, scanned) }
    }

    private func returnToBefore() {
        guard let last = before, let known = last.scanned[last.nav.current.path] else { return }
        before = nil
        isGoingDeeper = false
        (nav, scanned) = last
        show(known.report, growth: known.growth)
    }

    func dismissResult() { result = nil }

    func rescan() {
        remember()
        result = nil
        scanned = [:]
        scan()
    }

    private func scan() {
        guard let folder = nav?.current else { return }
        task?.cancel()
        error = nil
        if let known = scanned[folder.path] {
            isScanning = false
            show(known.report, growth: known.growth)
            return
        }
        report = nil
        isScanning = true
        task = Task {
            do {
                let found = try await MoleCLI.locate().analyze(folder)
                // A newer scan may have replaced this one while it ran.
                guard !Task.isCancelled else { return }
                let growth = compare(found)
                show(found, growth: growth)
                scanned[folder.path] = (found, growth)
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
                returnToBefore()
            }
            isScanning = false
        }
    }

    private func show(_ found: DiskReport, growth: ScanGrowth?) {
        self.growth = growth
        before = nil
        entries = found.entriesBySize
        report = found
        selection.refresh(with: entries + found.largeFilesBySize)
    }

    /// Compares with the baseline of this folder, then keeps this scan as the baseline if the old one is a day old.
    private func compare(_ found: DiskReport) -> ScanGrowth? {
        // A partial scan undercounts, so its numbers cannot be compared.
        guard found.scanStatus != .partial, found.scanStatus != .unavailable else { return nil }
        // An unreadable file is set aside, not overwritten, and never stops the scan from showing.
        var all = snapshots.loadOrSetAside() ?? ScanHistory()
        let sizes = Dictionary((found.entries ?? []).map { ($0.path, $0.size) }) { first, _ in first }
        let growth = all[found.path]?.growth(total: found.totalSize, sizes: sizes)
        all.record(found.path, total: found.totalSize, sizes: sizes)
        try? snapshots.save(all)
        return growth
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = String(localized: "Scan")
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.start(at: url)
        }
    }

    // MARK: Selection

    /// Items the Trash would refuse cannot be picked.
    func select(_ paths: Set<String>, among visible: [DiskReport.Entry]) {
        let protected = ProtectedPaths().load()
        selection.replace(visible: visible, with: paths.filter { TrashRefusal.reason(for: $0, protected: protected) == nil })
    }

    func toggle(_ entry: DiskReport.Entry) { selection.toggle(entry) }
    func deselect(_ paths: [String]) { selection.remove(paths) }

    func trash(_ entries: [DiskReport.Entry], using history: HistoryStore) async {
        isMoving = true
        defer { isMoving = false }
        let title = entries.count == 1 ? entries[0].name : String(localized: "\(entries.count) items from the disk map")
        let outcome = await OperationGate.shared.run(title) {
            await history.remove(entries.map { .init(path: $0.path, size: $0.size, purpose: .userFile) }, title: title)
        }
        guard let outcome else { return }
        result = outcome
        let failed = Set(outcome.failures.map(\.path))
        selection.remove(under: entries.map(\.path).filter { !failed.contains($0) })
        removeFromView(outcome.moved)
    }

    /// The scans already made lose what moved, so nothing is scanned again and the list keeps its place.
    private func removeFromView(_ moved: [TrashedItem]) {
        guard !moved.isEmpty else { return }
        let items = moved.map { (path: $0.original.path, size: $0.size) }
        scanned = scanned.compactMapValues { known in known.report.removing(items).map { ($0, known.growth) } }
        guard let folder = nav?.current.path else { return }
        if let updated = scanned[folder] {
            show(updated.report, growth: updated.growth)
        } else {
            // The folder itself moved, or was never scanned.
            before = nil
            scan()
        }
    }
}
