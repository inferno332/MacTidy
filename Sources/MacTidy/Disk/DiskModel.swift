// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

@MainActor @Observable
final class DiskModel {
    private(set) var trail: [URL] = []
    private(set) var report: DiskReport?
    private(set) var entries: [DiskReport.Entry] = []
    /// Size change per path since the previous complete scan of this folder.
    private(set) var growth: [String: Int64] = [:]
    private(set) var error: String?
    private(set) var isScanning = false
    private(set) var isMoving = false
    private(set) var result: RemovalResult?
    private var task: Task<Void, Never>?
    /// Folders already scanned, so going back does not scan again. Emptied by every change.
    @ObservationIgnored private var scanned: [String: (report: DiskReport, growth: [String: Int64])] = [:]
    private let snapshots = JSONStore<ScanHistory>(name: "scans.json")

    func start(at folder: URL) {
        trail = [folder]
        scanned = [:]
        scan()
    }

    func open(_ entry: DiskReport.Entry) {
        trail.append(URL(filePath: entry.path))
        scan()
    }

    func go(to index: Int) {
        guard trail.indices.contains(index), index < trail.count - 1 else { return }
        trail = Array(trail.prefix(index + 1))
        scan()
    }

    func back() {
        guard trail.count > 1 else { return }
        trail.removeLast()
        scan()
    }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    func dismissResult() { result = nil }

    func rescan() {
        result = nil
        scanned = [:]
        scan()
    }

    private func scan() {
        guard let folder = trail.last else { return }
        task?.cancel()
        error = nil
        if let known = scanned[folder.path] {
            isScanning = false
            growth = known.growth
            entries = known.report.entriesBySize
            report = known.report
            return
        }
        report = nil
        isScanning = true
        task = Task {
            do {
                let found = try await MoleCLI.locate().analyze(folder)
                // A newer scan may have replaced this one while it ran.
                guard !Task.isCancelled else { return }
                compare(found)
                entries = found.entriesBySize
                report = found
                scanned[folder.path] = (found, growth)
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            isScanning = false
        }
    }

    private func compare(_ found: DiskReport) {
        growth = [:]
        // A partial scan undercounts, so its numbers cannot be compared.
        guard found.scanStatus != .partial, found.scanStatus != .unavailable else { return }
        var all = snapshots.load() ?? ScanHistory()
        let sizes = Dictionary((found.entries ?? []).map { ($0.path, $0.size) }) { first, _ in first }
        if let old = all[found.path] {
            growth = sizes.reduce(into: [:]) { changes, item in
                if let before = old[item.key], before != item.value { changes[item.key] = item.value - before }
            }
        }
        all.record(found.path, sizes: sizes)
        try? snapshots.save(all)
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

    func trash(_ entry: DiskReport.Entry, using history: HistoryStore) async {
        isMoving = true
        defer { isMoving = false }
        let outcome = await history.remove(
            [.init(path: entry.path, size: entry.size, purpose: .userFile)], title: entry.name)
        result = outcome
        if !outcome.moved.isEmpty {
            scanned = [:]
            scan()
        }
    }
}
