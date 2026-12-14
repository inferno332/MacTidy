// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class MaintenanceModel {
    enum Outcome: Equatable { case running, done, failed(String) }
    private(set) var outcomes: [MaintenanceTask: Outcome] = [:]

    func run(_ task: MaintenanceTask) async {
        guard outcomes[task] != .running else { return }
        outcomes[task] = .running
        do {
            try await task.run()
            outcomes[task] = .done
        } catch { outcomes[task] = .failed(error.localizedDescription) }
    }
}
