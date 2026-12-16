// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

/// Shared by the overview, the process page and the menu bar panel.
@MainActor @Observable
final class ProcessesModel {
    enum Scope {
        /// Reads every process's memory and follows the main window.
        case page
        /// Cheaper, and runs for as long as the panel is open.
        case panel
    }

    enum StopResult: Equatable {
        case quit(String)
        /// The app has not quit yet, perhaps because it asks whether to save.
        case stillOpen(RunningProcess)
        case failed(String)
    }

    private(set) var processes: [RunningProcess] = []
    private(set) var groups: [ProcessGroup] = []
    private(set) var stopResult: StopResult?
    /// A failed quit stays visible; a failed reading clears with the next good one.
    var error: String? {
        if case let .failed(message) = stopResult { return message }
        return readError
    }
    private var readError: String?
    /// Only listed while memory is tight, and only by the page.
    private(set) var idleHelpers: [IdleHelper] = []
    private let scope: Scope
    /// Gets every reading, so long-lasting load can be noticed elsewhere.
    @ObservationIgnored var onRead: ([RunningProcess]) -> Void = { _ in }
    @ObservationIgnored private var systemMemory: (values: [Int32: Int64], time: ContinuousClock.Instant)?
    @ObservationIgnored private var cpu = ProcessCPU()

    init(scope: Scope = .page) { self.scope = scope }

    /// Runs while a page shows it; leaving the page cancels it.
    func watch() async {
        await refresh()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled, scope == .panel || NSApplication.shared.windows.contains(where: { $0.canBecomeMain && $0.occlusionState.contains(.visible) }) {
                await refresh()
            }
        }
    }

    func refresh() async {
        do {
            // Show the list at once; the slow reading follows.
            if processes.isEmpty { show(try await ProcessList.current()) }
            if scope == .page, systemMemory.map({ $0.time.duration(to: .now) > .seconds(60) }) ?? true {
                systemMemory = (try await ProcessList.systemMemory(), .now)
            }
            show(try await ProcessList.current(systemMemory: systemMemory?.values ?? [:]))
            readError = nil
        } catch { if !Task.isCancelled { readError = error.localizedDescription } }
    }

    private func show(_ list: [RunningProcess]) {
        processes = cpu.apply(to: list)
        // The app quit later, after the user answered its question.
        if case let .stillOpen(process) = stopResult, !list.contains(where: { $0.pid == process.pid && $0.name == process.name }) {
            stopResult = .quit(process.name)
        }
        groups = ProcessGroup.build(processes)
        onRead(processes)
        if scope == .page { idleHelpers = IdleHelpers.find(in: processes, pressure: IdleHelpers.pressure()) }
    }

    func dismissResult() { stopResult = nil }

    func stop(_ process: RunningProcess, force: Bool) async {
        do {
            try request(process, force: force)
        } catch {
            stopResult = .failed("\(process.name): \(error.localizedDescription)")
            await refresh()
            return
        }
        stopResult = nil
        let hasEnded = await ProcessList.waitForExit(process)
        if hasEnded {
            stopResult = .quit(process.name)
            clearLater(process.name)
        } else {
            stopResult = force ? .failed(String(localized: "\(process.name) did not respond to Force Quit.")) : .stillOpen(process)
        }
        await refresh()
    }

    /// Asking an app to quit lets it offer to save; a signal does not.
    private func request(_ process: RunningProcess, force: Bool) throws {
        if !force, process.canStop, let app = NSRunningApplication(processIdentifier: process.pid),
           app.executableURL?.lastPathComponent == process.name, app.bundleURL?.pathExtension == "app" {
            guard app.terminate() else { throw ProcessListError.failed(String(localized: "macOS did not pass on the request.")) }
        } else {
            try ProcessList.stop(process, force: force)
        }
    }

    private func clearLater(_ name: String) {
        Task {
            try? await Task.sleep(for: .seconds(4))
            if stopResult == .quit(name) { stopResult = nil }
        }
    }
}
