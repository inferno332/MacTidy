// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

@MainActor @Observable
final class StatusModel {
    private(set) var status: SystemStatus?
    private(set) var checked: Date?
    private(set) var error: String?
    private(set) var isLoading = false

    /// Costs seconds of CPU time, so it runs on request and never on a timer.
    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            status = try await MoleCLI.locate().status()
            checked = .now
            error = nil
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}
