// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import Network
import TidyCore

/// One sampler shared by the window and the menu bar.
@MainActor @Observable
final class LiveModel {
    enum Series: Hashable { case cpu, gpu, memory, received, sent, power, heat }
    static let historyLength = 45
    static let tellsDiskFullKey = "notifiesDiskFull"
    /// True from the warning until the disk has room again.
    private static let toldDiskFullKey = "diskNotificationSent"
    private(set) var metrics: LiveMetrics?
    private(set) var details: DetailMetrics?
    private(set) var history: [Series: [Double]] = [:]
    /// Highest speeds since MacTidy started, in bytes per second.
    private(set) var peakReceived = 0.0
    private(set) var peakSent = 0.0
    /// Highest CPU temperature of the last five minutes.
    private(set) var cpuHeatPeak: Double?
    @ObservationIgnored private var heatPeak = RecentPeak(window: 300)
    /// How the Mac reaches the network, such as "Wi-Fi".
    private(set) var connection: String?
    @ObservationIgnored private let path = NWPathMonitor()
    /// Rounded for the menu bar, so it redraws only when the text changes.
    private(set) var menuText = "–"
    /// Set while the overview page is open. The window may still be closed or covered.
    @ObservationIgnored var showsDetails = false { didSet { if showsDetails { readNow() } } }
    /// Set by the menu bar panel.
    @ObservationIgnored var isPanelOpen = false { didSet { if isPanelOpen { readNow() } } }
    /// A program that has kept the processor busy for minutes.
    private(set) var busyProcess: String?
    @ObservationIgnored private var sustained = SustainedCPU()
    private(set) var isDriveFailing = false
    @ObservationIgnored private var hasAskedDrive = false
    @ObservationIgnored private var sampler = LiveSampler()
    @ObservationIgnored private var detailSampler = DetailSampler()
    @ObservationIgnored private var diskAlert = DiskAlert(hasNotified: UserDefaults.standard.bool(forKey: LiveModel.toldDiskFullKey))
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
        // Graphics, sensor and battery readings are the costly part, so skip them when
        // neither the overview nor the menu bar panel shows them.
        let showsPage = showsDetails && NSApplication.shared.windows.contains { $0.canBecomeMain && $0.occlusionState.contains(.visible) }
        let isWatched = showsPage || isPanelOpen
        let layout = MenuBarLayout.load()
        let new = isWatched ? sampler.sample() : sampler.sample(for: layout.metrics)
        if isWatched {
            metrics = new
            details = detailSampler.sample()
            record(new)
            checkDriveOnce()
        }
        checkDisk()
        let sensors = isWatched ? details : layout.needsSensors
            ? detailSampler.sampleSensors(includingPower: layout.metrics.contains(.power)) : nil
        let text = layout.text(live: new, details: sensors) { $0.label }
        if text != menuText { menuText = text }
        return new.cpuPercent == nil
    }

    /// So neither the page nor the panel judges the Mac by old values or none.
    private func readNow() {
        metrics = sampler.sample()
        details = detailSampler.sample()
    }

    /// What deserves attention. The overview adds what only it knows.
    func advice(batteryCapacity: Int? = nil, brokenStartupItems: Int = 0, newStartupItems: Int = 0) -> [HealthAdvice] {
        HealthAdvice.evaluate(disk: metrics?.disk, details: details, batteryCapacity: batteryCapacity,
                              brokenStartupItems: brokenStartupItems, newStartupItems: newStartupItems,
                              busyProcess: busyProcess, heat: ProcessInfo.processInfo.thermalState, isDriveFailing: isDriveFailing)
    }

    /// Takes the process lists that the pages and the panel read anyway.
    func track(_ processes: [RunningProcess]) {
        let name = sustained.add(processes)
        if name != busyProcess { busyProcess = name }
    }

    private func checkDriveOnce() {
        guard !hasAskedDrive else { return }
        hasAskedDrive = true
        Task { isDriveFailing = await DriveHealth.isFailing() }
    }

    /// Off unless the user asked for it in Settings.
    private func checkDisk() {
        guard UserDefaults.standard.bool(forKey: Self.tellsDiskFullKey), diskAlert.isDue(),
              let disk = sampler.diskUsage() else { return }
        let wasTold = diskAlert.hasNotified
        let shouldTell = diskAlert.shouldNotify(disk)
        if diskAlert.hasNotified != wasTold { UserDefaults.standard.set(diskAlert.hasNotified, forKey: Self.toldDiskFullKey) }
        if shouldTell { Notifier.shared.post(.diskFull, title: String(localized: "Your disk is almost full"), body: String(localized: "\(bytes(disk.free)) left. Choose Clean Up to free some space."), hasSound: true) }
    }

    private func record(_ new: LiveMetrics) {
        let values: [(Series, Double?)] = [
            (.cpu, new.cpuPercent), (.gpu, new.gpuPercent), (.memory, new.memory?.percent),
            (.received, new.network?.bytesIn), (.sent, new.network?.bytesOut),
            (.power, details?.battery?.systemWatts), (.heat, details?.cpuTemperature),
        ]
        peakReceived = max(peakReceived, new.network?.bytesIn ?? 0)
        peakSent = max(peakSent, new.network?.bytesOut ?? 0)
        if let heat = details?.cpuTemperature { cpuHeatPeak = heatPeak.add(heat) }
        var next = history
        for (series, value) in values { if let value { next[series] = (next[series] ?? []).suffix(Self.historyLength - 1) + [value] } }
        history = next
    }
}
