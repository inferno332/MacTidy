// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import Network
import TidyCore

/// One sampler shared by the window and the menu bar.
@MainActor @Observable
final class LiveModel {
    enum Series: Hashable { case cpu, gpu, memory, received, sent, power, heat }
    static let historyLength = 45
    private(set) var metrics: LiveMetrics?
    private(set) var details: DetailMetrics?
    private(set) var history: [Series: [Double]] = [:]
    /// How the Mac reaches the network, such as "Wi-Fi".
    private(set) var connection: String?
    @ObservationIgnored private let path = NWPathMonitor()
    /// Rounded for the menu bar, so it redraws only when the text changes.
    private(set) var menuText = "–"
    /// Set while the overview page is open.
    @ObservationIgnored var showsDetails = false {
        // Read once right away, so the page never judges the Mac without data.
        didSet {
            guard showsDetails else { return }
            metrics = sampler.sample()
            details = detailSampler.sample()
        }
    }
    @ObservationIgnored private var sampler = LiveSampler()
    @ObservationIgnored private var detailSampler = DetailSampler()
    @ObservationIgnored private var diskAlert = DiskAlert(
        lastNotified: UserDefaults.standard.object(forKey: DiskNotifier.lastKey) as? Date)
    @ObservationIgnored private var task: Task<Void, Never>?

    init() {
        path.pathUpdateHandler = { [weak self] path in
            let name = path.status != .satisfied ? String(localized: "Offline")
                : path.usesInterfaceType(.wifi) ? "Wi-Fi" : path.usesInterfaceType(.wiredEthernet) ? String(localized: "Ethernet") : String(localized: "Other")
            Task { @MainActor in if self?.connection != name { self?.connection = name } }
        }
        path.start(queue: .global(qos: .utility))
        task = Task { [weak self] in
            while !Task.isCancelled {
                guard let isFirst = self?.sample() else { return }
                // A short first gap makes the rate-based meters appear quickly.
                try? await Task.sleep(for: isFirst ? .milliseconds(500) : .seconds(2))
            }
        }
    }

    private func sample() -> Bool {
        // Graphics and battery readings are the costly part, so skip them when
        // neither the overview nor the menu bar panel shows them. The panel cannot
        // become main, and the status item's own window cannot become key.
        let visible = NSApplication.shared.windows.filter { $0.canBecomeKey && $0.occlusionState.contains(.visible) }
        let showsPage = showsDetails && visible.contains(where: \.canBecomeMain)
        let isWatched = showsPage || visible.contains { !$0.canBecomeMain }
        let new = isWatched ? sampler.sample() : sampler.sampleBasics()
        if isWatched {
            metrics = new
            if showsPage { details = detailSampler.sample() }
            record(new, withDetails: showsPage)
        }
        checkDisk()
        let content = MenuBarContent.current
        let parts = [content.showsCPU ? new.cpuPercent : nil, content.showsMemory ? new.memory?.percent : nil]
        let text = parts.compactMap { $0.map { "\(Int($0.rounded()))%" } }.joined(separator: " · ")
        if text != menuText { menuText = text }
        return new.cpuPercent == nil
    }

    /// Off unless the user asked for it in Settings.
    private func checkDisk() {
        guard UserDefaults.standard.bool(forKey: DiskNotifier.enabledKey), diskAlert.isDue(),
              let disk = sampler.diskUsage(), diskAlert.shouldNotify(disk) else { return }
        UserDefaults.standard.set(diskAlert.lastNotified, forKey: DiskNotifier.lastKey)
        DiskNotifier.notify(free: disk.total - disk.used)
    }

    private func record(_ new: LiveMetrics, withDetails: Bool) {
        let values: [(Series, Double?)] = [
            (.cpu, new.cpuPercent), (.gpu, new.gpuPercent), (.memory, new.memory?.percent),
            (.received, new.network?.bytesIn), (.sent, new.network?.bytesOut),
            (.power, withDetails ? details?.battery?.systemWatts : nil), (.heat, withDetails ? details?.cpuTemperature : nil),
        ]
        var next = history
        for (series, value) in values { if let value { next[series] = (next[series] ?? []).suffix(Self.historyLength - 1) + [value] } }
        history = next
    }
}
