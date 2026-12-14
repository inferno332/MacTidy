// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit.pwr_mgt

/// Holds the screen on. macOS drops the hold by itself if the app quits.
@MainActor @Observable
final class KeepAwake {
    private(set) var isOn = false
    /// Nil while on means until turned off.
    private(set) var end: Date?
    private(set) var error: String?
    @ObservationIgnored private var assertion: IOPMAssertionID = 0
    @ObservationIgnored private var timer: Task<Void, Never>?
    /// The timer counts real time, so a clock change moves only the shown end.
    @ObservationIgnored private var deadline: ContinuousClock.Instant?

    init() {
        NotificationCenter.default.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateEnd() }
        }
    }

    private func updateEnd() {
        end = deadline.map { .now.addingTimeInterval(ContinuousClock.now.duration(to: $0) / .seconds(1)) }
    }

    func start(minutes: Int?) {
        stop()
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "MacTidy keeps the display on" as CFString, &assertion)
        guard result == kIOReturnSuccess else {
            error = String(localized: "macOS did not allow keeping the Mac awake.")
            return
        }
        error = nil
        isOn = true
        guard let minutes else { return }
        let deadline = ContinuousClock.now + .seconds(minutes * 60)
        self.deadline = deadline
        updateEnd()
        timer = Task { [weak self] in
            try? await Task.sleep(until: deadline, clock: .continuous)
            if !Task.isCancelled { self?.stop() }
        }
    }

    func stop() {
        timer?.cancel()
        if isOn { IOPMAssertionRelease(assertion) }
        isOn = false
        deadline = nil
        end = nil
    }
}
