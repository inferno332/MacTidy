// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import Network
import RolyCore

/// Executes IOKit, SMC sensor, battery, network and disk-capacity sampling strictly off
/// `@MainActor` so live polling never blocks UI frames or tab switches.
private actor LiveSampleWorker {
    struct Reading: Sendable {
        let metrics: LiveMetrics
        let details: DetailMetrics?
        let sensors: DetailMetrics?
        let diskForAlert: LiveMetrics.Usage?
        let memoryPressure: DetailMetrics.Pressure
    }

    private var sampler = LiveSampler()
    private var detailSampler = DetailSampler()

    func sample(isWatched: Bool, isWindowVisible: Bool, layout: MenuBarLayout, needsDiskAlert: Bool) -> Reading {
        let metrics: LiveMetrics
        if isWatched {
            metrics = sampler.sample()
        } else if isWindowVisible {
            var needed = Set(layout.metrics)
            needed.formUnion([.memory, .disk, .network])
            metrics = sampler.sample(for: Array(needed))
        } else {
            metrics = sampler.sample(for: layout.metrics)
        }
        let details = isWatched ? detailSampler.sample() : nil
        let sensors = isWatched ? details : (layout.needsSensors
            ? detailSampler.sampleSensors(includingPower: layout.metrics.contains(.power)) : nil)
        let diskForAlert = needsDiskAlert ? (metrics.disk ?? sampler.diskUsage()) : nil
        let pressure = details?.memory?.pressure ?? ((isWatched || isWindowVisible) ? IdleHelpers.pressure() : .normal)
        return Reading(metrics: metrics, details: details, sensors: sensors, diskForAlert: diskForAlert, memoryPressure: pressure)
    }

    func readNow() -> (LiveMetrics, DetailMetrics) {
        (sampler.sample(), detailSampler.sample())
    }
}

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
    /// Live memory pressure updated whenever the window is visible, matching `HealthAdvice`.
    private(set) var memoryPressure: DetailMetrics.Pressure = .normal
    /// Empties when nothing was watched for a while, so a chart never joins two moments far apart.
    private(set) var history: [Series: [Double]] = [:]
    @ObservationIgnored private var lastRecord: ContinuousClock.Instant?
    /// Highest speeds since Roly started, in bytes per second.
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
    @ObservationIgnored var showsDetails = false { didSet { if showsDetails && !oldValue { triggerReadNow() } } }
    /// Set by the menu bar panel.
    @ObservationIgnored var isPanelOpen = false { didSet { if isPanelOpen && !oldValue { triggerReadNow() } } }
    /// A program that has kept the processor busy for minutes.
    private(set) var busyProcess: String?
    @ObservationIgnored private var sustained = SustainedCPU()
    private(set) var isDriveFailing = false
    @ObservationIgnored private var hasAskedDrive = false
    @ObservationIgnored private let worker = LiveSampleWorker()
    @ObservationIgnored private var immediateReadTask: Task<Void, Never>?
    @ObservationIgnored private var diskAlert = DiskAlert(hasNotified: UserDefaults.standard.bool(forKey: LiveModel.toldDiskFullKey))

    init() {
        path.pathUpdateHandler = { [weak self] path in
            let name = path.status != .satisfied ? String(localized: "Offline")
                : path.usesInterfaceType(.wifi) ? "Wi-Fi" : path.usesInterfaceType(.wiredEthernet) ? String(localized: "Ethernet") : String(localized: "Other")
            Task { @MainActor in if self?.connection != name { self?.connection = name } }
        }
        path.start(queue: .global(qos: .utility))
        Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let isFirst = await self.sample()
                // A short first gap makes the rate-based meters appear quickly.
                try? await Task.sleep(for: isFirst ? .milliseconds(500) : .seconds(2))
            }
        }
    }

    private func sample() async -> Bool {
        // Graphics, sensor and battery readings are the costly part, so skip them when
        // neither the overview nor the menu bar panel shows them. Lightweight RAM, disk
        // and network readings still update while the main window is visible on any tab.
        let isWindowVisible = NSApplication.shared.windows.contains { $0.canBecomeMain && $0.occlusionState.contains(.visible) }
        let isWatched = (showsDetails && isWindowVisible) || isPanelOpen
        let layout = MenuBarLayout.load()
        let needsDiskAlert = UserDefaults.standard.bool(forKey: Self.tellsDiskFullKey) && diskAlert.isDue()
        let reading = await worker.sample(isWatched: isWatched, isWindowVisible: isWindowVisible, layout: layout, needsDiskAlert: needsDiskAlert)

        if isWatched {
            if metrics != reading.metrics { metrics = reading.metrics }
            if details != reading.details { details = reading.details }
            if memoryPressure != reading.memoryPressure { memoryPressure = reading.memoryPressure }
            record(reading.metrics)
            checkDriveOnce()
        } else if isWindowVisible {
            if metrics != reading.metrics { metrics = reading.metrics }
            if memoryPressure != reading.memoryPressure { memoryPressure = reading.memoryPressure }
        }
        if let disk = reading.diskForAlert { checkDisk(disk) }
        let text = layout.text(live: reading.metrics, details: reading.sensors) { $0.label }
        if text != menuText { menuText = text }
        return reading.metrics.cpuPercent == nil
    }

    /// So neither the page nor the panel judges the Mac by old values or none, without blocking the main thread.
    private func triggerReadNow() {
        immediateReadTask?.cancel()
        immediateReadTask = Task { [weak self] in
            guard let self else { return }
            let (newMetrics, newDetails) = await self.worker.readNow()
            guard !Task.isCancelled else { return }
            if self.metrics != newMetrics { self.metrics = newMetrics }
            if self.details != newDetails { self.details = newDetails }
            if let pressure = newDetails.memory?.pressure, self.memoryPressure != pressure {
                self.memoryPressure = pressure
            }
        }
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
    private func checkDisk(_ disk: LiveMetrics.Usage) {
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
        let nextPeakR = max(peakReceived, new.network?.bytesIn ?? 0)
        if nextPeakR != peakReceived { peakReceived = nextPeakR }
        let nextPeakS = max(peakSent, new.network?.bytesOut ?? 0)
        if nextPeakS != peakSent { peakSent = nextPeakS }
        if let heat = details?.cpuTemperature {
            let nextHeatPeak = heatPeak.add(heat)
            if nextHeatPeak != cpuHeatPeak { cpuHeatPeak = nextHeatPeak }
        }
        let isLate = lastRecord.map { $0.duration(to: .now) > .seconds(8) } ?? false
        lastRecord = .now
        var next = isLate ? [:] : history
        for (series, value) in values { if let value { next[series] = (next[series] ?? []).suffix(Self.historyLength - 1) + [value] } }
        if next != history { history = next }
    }
}
