// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit.pwr_mgt
import TidyCore

/// Keeps the Mac awake, with the screen on or only the work going. macOS drops
/// the hold by itself if the app quits, so the choice is saved and taken up
/// again at the next launch.
@MainActor @Observable
final class KeepAwake {
    private(set) var isOn = false
    /// Let go because the battery is low. It resumes on power.
    private(set) var isPaused = false
    /// Nil while on means until turned off.
    private(set) var end: Date?
    private(set) var error: String?
    /// Keeps the Mac working but lets the display turn off. Closing the lid still sleeps.
    var letsScreenSleep: Bool {
        didSet {
            defaults.set(letsScreenSleep, forKey: Self.screenKey)
            if isOn && !isPaused { hold() }
        }
    }
    @ObservationIgnored private var assertion: IOPMAssertionID = 0
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var power: AwakePower?
    /// The timer counts real time, so a clock change moves only the shown end.
    @ObservationIgnored private var deadline: ContinuousClock.Instant?
    @ObservationIgnored private let defaults = UserDefaults.standard
    private static let screenKey = "keepAwakeLetsScreenSleep"
    private static let sessionKey = "keepAwakeSession"

    init() {
        letsScreenSleep = defaults.bool(forKey: Self.screenKey)
        NotificationCenter.default.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateEnd() }
        }
        resume()
    }

    /// What the menu bar panel says.
    var status: String {
        if isPaused { return String(localized: "Paused at \(AwakePolicy.lowBatteryPercent)%") }
        guard let end else { return String(localized: "Keeping Mac awake") }
        return String(localized: "Keeping Mac awake until \(end.formatted(date: .omitted, time: .shortened))")
    }

    func start(minutes: Int?) { start(until: minutes.map { .now.addingTimeInterval(Double($0) * 60) }) }

    func start(until end: Date?) {
        stop()
        AwakeNotice.askPermission()
        begin(until: end)
    }

    func stop() { finish(notify: false) }

    private func begin(until end: Date?) {
        isOn = true
        error = nil
        if let end {
            let remaining = max(end.timeIntervalSinceNow, 0)
            let deadline = ContinuousClock.now + .seconds(remaining)
            self.deadline = deadline
            updateEnd()
            timer = Task { [weak self] in
                try? await Task.sleep(until: deadline, clock: .continuous)
                if !Task.isCancelled { self?.finish(notify: true) }
            }
        }
        save(Session(deadline: end))
        hold()
        power = AwakePower { [weak self] in self?.checkBattery() }
        checkBattery()
    }

    /// Takes up a choice that was saved before the app quit, if it has not run out.
    private func resume() {
        guard let data = defaults.data(forKey: Self.sessionKey),
              let session = try? JSONDecoder().decode(Session.self, from: data) else { return }
        if session.isActive(at: .now) { begin(until: session.deadline) } else { defaults.removeObject(forKey: Self.sessionKey) }
    }

    private func finish(notify: Bool) {
        let wasOn = isOn
        timer?.cancel()
        power?.stop()
        power = nil
        release()
        isOn = false
        isPaused = false
        deadline = nil
        end = nil
        defaults.removeObject(forKey: Self.sessionKey)
        if wasOn && notify { AwakeNotice.post(String(localized: "Keep Awake ended"), body: String(localized: "Your Mac can sleep again.")) }
    }

    private func checkBattery() {
        let low = AwakePower.battery().map { AwakePolicy.shouldPause(percent: $0.percent, onBattery: $0.isOnBattery) } ?? false
        guard low != isPaused else { return }
        isPaused = low
        if low {
            release()
            AwakeNotice.post(String(localized: "Keep Awake paused"),
                             body: String(localized: "The battery is at \(AwakePolicy.lowBatteryPercent)%. It resumes when you plug in."))
        } else {
            hold()
        }
    }

    private func hold() {
        release()
        let type = letsScreenSleep ? kIOPMAssertPreventUserIdleSystemSleep : kIOPMAssertPreventUserIdleDisplaySleep
        let name = letsScreenSleep ? "MacTidy keeps the Mac awake" : "MacTidy keeps the display on"
        let result = IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), name as CFString, &assertion)
        error = result == kIOReturnSuccess ? nil : String(localized: "macOS did not allow keeping the Mac awake.")
    }

    private func release() {
        if assertion != 0 { IOPMAssertionRelease(assertion) }
        assertion = 0
    }

    private func updateEnd() {
        end = deadline.map { .now.addingTimeInterval(ContinuousClock.now.duration(to: $0) / .seconds(1)) }
    }

    private typealias Session = AwakePolicy.Session
    private func save(_ session: Session) { defaults.set(try? JSONEncoder().encode(session), forKey: Self.sessionKey) }
}
