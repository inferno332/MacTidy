// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

/// Shared by the overview and the process page.
@MainActor @Observable
final class ProcessesModel {
    private(set) var processes: [RunningProcess] = []
    private(set) var groups: [ProcessGroup] = []
    /// A failed quit stays visible; a failed reading clears with the next good one.
    var error: String? { stopError ?? readError }
    private var stopError: String?
    private var readError: String?
    var selection: RunningProcess.ID?
    var selected: RunningProcess? { processes.first { $0.id == selection } }
    @ObservationIgnored private var systemMemory: (values: [Int32: Int64], time: ContinuousClock.Instant)?

    /// Runs while a page shows it; leaving the page cancels it.
    func watch() async {
        await refresh()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled, NSApplication.shared.windows.contains(where: { $0.canBecomeMain && $0.occlusionState.contains(.visible) }) {
                await refresh()
            }
        }
    }

    func refresh() async {
        do {
            // Show the list at once; the slow reading follows.
            if processes.isEmpty { show(try await ProcessList.current()) }
            if systemMemory.map({ $0.time.duration(to: .now) > .seconds(60) }) ?? true {
                systemMemory = (try await ProcessList.systemMemory(), .now)
            }
            show(try await ProcessList.current(systemMemory: systemMemory?.values ?? [:]))
            readError = nil
        } catch { if !Task.isCancelled { readError = error.localizedDescription } }
    }

    private func show(_ list: [RunningProcess]) {
        processes = list
        groups = ProcessGroup.build(list)
    }

    func stop(_ process: RunningProcess, force: Bool) async {
        do {
            // Asking an app to quit lets it offer to save; a signal does not.
            if !force, process.canStop, let app = NSRunningApplication(processIdentifier: process.pid),
               app.executableURL?.lastPathComponent == process.name, app.bundleURL?.pathExtension == "app" {
                app.terminate()
            } else {
                try ProcessList.stop(process, force: force)
            }
            stopError = nil
        } catch { stopError = "\(process.name): \(error.localizedDescription)" }
        try? await Task.sleep(for: .milliseconds(600))
        await refresh()
    }
}
