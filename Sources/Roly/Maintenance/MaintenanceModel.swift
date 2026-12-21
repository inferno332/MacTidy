// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore

@MainActor @Observable
final class MaintenanceModel {
    enum Outcome: Equatable { case running, done, wasNotRunning, failed(String) }
    private(set) var outcomes: [MaintenanceTask: Outcome] = [:]
    private(set) var lastRun: [MaintenanceTask: Date]
    let finds = MaintenanceFindsModel()

    private let defaults: UserDefaults
    private static let lastRunKey = "maintenanceLastRun"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.dictionary(forKey: Self.lastRunKey) as? [String: Date] ?? [:]
        lastRun = Dictionary(uniqueKeysWithValues: saved.compactMap { key, date in
            MaintenanceTask(rawValue: key).map { ($0, date) }
        })
    }

    func run(_ task: MaintenanceTask) async {
        guard outcomes[task] != .running else { return }
        outcomes[task] = .running
        do {
            outcomes[task] = try await task.run() == .done ? .done : .wasNotRunning
            lastRun[task] = .now
            defaults.set(Dictionary(uniqueKeysWithValues: lastRun.map { ($0.key.rawValue, $0.value) }), forKey: Self.lastRunKey)
        } catch { outcomes[task] = .failed(error.localizedDescription) }
    }
}
