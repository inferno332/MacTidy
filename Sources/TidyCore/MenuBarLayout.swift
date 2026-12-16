// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A reading the menu bar item can show. Each one comes from a source MacTidy already samples.
public enum MenuBarMetric: String, CaseIterable, Identifiable, Sendable {
    case cpu, gpu, memory, disk, temperature, fan, battery, power, network
    public var id: Self { self }

    /// Temperature, fan and power come from the sensor sampler, which costs more.
    var needsSensors: Bool { self == .temperature || self == .fan || self == .power }

    /// The text for this reading, or nil while it is unknown.
    func value(live: LiveMetrics, details: DetailMetrics?) -> String? {
        switch self {
        case .cpu: live.cpuPercent.map(Self.percent)
        case .gpu: live.gpuPercent.map(Self.percent)
        case .memory: live.memory.map { Self.percent($0.percent) }
        case .disk: live.disk.map { Self.percent($0.percent) }
        case .battery: live.battery.map { "\($0.percent)%" }
        case .temperature: details?.cpuTemperature.map { "\(Temperature.degrees($0))°" }
        case .fan: details?.fans.max().map { "\(Int($0.rounded())) rpm" }
        case .power: details?.battery?.systemWatts.map { $0 < 10 ? String(format: "%.1f W", $0) : "\(Int($0.rounded())) W" }
        case .network: live.network.map { "↓\(Self.speed($0.bytesIn)) ↑\(Self.speed($0.bytesOut))" }
        }
    }

    private static func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }

    private static func speed(_ bytesPerSecond: Double) -> String {
        bytesPerSecond < 1_000_000 ? "\(Int(bytesPerSecond / 1000))K" : String(format: "%.1fM", bytesPerSecond / 1_000_000)
    }
}

/// What the menu bar item shows: up to four readings, in the order chosen.
public struct MenuBarLayout: Equatable, Sendable {
    public static let maxMetrics = 4
    public static let metricsKey = "menuBarMetrics", iconKey = "menuBarShowsIcon", labelsKey = "menuBarShowsLabels", awakeKey = "menuBarShowsAwake"
    /// What the old "Next to the icon" setting offered.
    static let legacyKey = "menuBarContent"
    public static let standard = MenuBarLayout(metrics: [.cpu, .memory])

    public var metrics: [MenuBarMetric]
    public var showsIcon = true
    public var showsLabels = false
    /// A cup takes the icon's place while Keep Awake is on.
    public var showsAwake = true

    public init(metrics: [MenuBarMetric], showsIcon: Bool = true, showsLabels: Bool = false, showsAwake: Bool = true) {
        self.metrics = Array(metrics.reduce(into: [MenuBarMetric]()) { if !$0.contains($1) { $0.append($1) } }.prefix(Self.maxMetrics))
        self.showsIcon = showsIcon
        self.showsLabels = showsLabels
        self.showsAwake = showsAwake
    }

    public enum Icon: Sendable { case gauge, awake }
    /// The icon to show next to `text`. One stays when nothing else would be left to click.
    public func icon(isAwake: Bool, text: String) -> Icon? {
        if isAwake && showsAwake { return .awake }
        return showsIcon || text.isEmpty ? .gauge : nil
    }

    public var needsSensors: Bool { metrics.contains(where: \.needsSensors) }

    public static func load(from defaults: UserDefaults = .standard) -> MenuBarLayout {
        let metrics: [MenuBarMetric]
        if let stored = defaults.string(forKey: metricsKey) {
            metrics = stored.split(separator: ",").compactMap { MenuBarMetric(rawValue: String($0)) }
        } else {
            switch defaults.string(forKey: legacyKey) {
            case "cpu": metrics = [.cpu]
            case "memory": metrics = [.memory]
            case "icon": metrics = []
            default: metrics = standard.metrics
            }
        }
        return .init(metrics: metrics, showsIcon: defaults.object(forKey: iconKey) as? Bool ?? true,
                     showsLabels: defaults.bool(forKey: labelsKey),
                     showsAwake: defaults.object(forKey: awakeKey) as? Bool ?? true)
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(metrics.map(\.rawValue).joined(separator: ","), forKey: Self.metricsKey)
        defaults.set(showsIcon, forKey: Self.iconKey)
        defaults.set(showsLabels, forKey: Self.labelsKey)
        defaults.set(showsAwake, forKey: Self.awakeKey)
    }

    /// The readings joined for the menu bar. `label` names a reading when labels are on.
    public func text(live: LiveMetrics, details: DetailMetrics?, label: (MenuBarMetric) -> String) -> String {
        metrics.compactMap { metric in
            metric.value(live: live, details: details).map { showsLabels && metric != .network ? "\(label(metric)) \($0)" : $0 }
        }
        .joined(separator: " · ")
    }
}
