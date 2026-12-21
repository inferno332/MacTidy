// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

@Suite struct SustainedCPUTests {
    private let start = ContinuousClock.now

    private func process(_ pid: Int32 = 7, name: String = "loop", seconds: Double, started: UInt64 = 1) -> RunningProcess {
        var process = RunningProcess(pid: pid, owner: 501, cpu: 0, memory: 0, path: "/opt/" + name)
        process.cpuTime = UInt64(seconds * 1e9)
        process.started = started
        return process
    }

    /// Feeds one look every 3 seconds at a steady load.
    private func run(_ tracker: inout SustainedCPU, load: Double, from: Int = 0, to: Int) -> String? {
        var found: String?
        for second in stride(from: from, through: to, by: 3) {
            found = tracker.add([process(seconds: Double(second) * load)], now: start + .seconds(second))
        }
        return found
    }

    @Test func reportsOnlyAfterFiveMinutes() {
        var tracker = SustainedCPU()
        #expect(run(&tracker, load: 1.5, to: 297) == nil)
        #expect(run(&tracker, load: 1.5, from: 300, to: 330) == "loop")
    }

    @Test func oneCoreOrLessIsFine() {
        var tracker = SustainedCPU()
        #expect(run(&tracker, load: 0.9, to: 900) == nil)
    }

    @Test func looksMayBeFarApart() {
        var tracker = SustainedCPU()
        #expect(tracker.add([process(seconds: 10)], now: start) == nil)
        #expect(tracker.add([process(seconds: 1300)], now: start + .seconds(600)) == "loop")
    }

    @Test func clearsWhenTheProcessCalmsDownOrQuits() {
        var tracker = SustainedCPU()
        #expect(run(&tracker, load: 2, to: 330) == "loop")
        #expect(tracker.add([process(seconds: 661)], now: start + .seconds(400)) == nil)
        #expect(tracker.add([], now: start + .seconds(430)) == nil)
    }

    @Test func newProgramWithTheSameNumberStartsOver() {
        var tracker = SustainedCPU()
        _ = tracker.add([process(seconds: 0)], now: start)
        #expect(tracker.add([process(seconds: 900, started: 2)], now: start + .seconds(600)) == nil)
    }

    @Test func namesTheOneThatIsBusyLongest() {
        var tracker = SustainedCPU()
        _ = tracker.add([process(1, name: "old", seconds: 0)], now: start)
        _ = tracker.add([process(1, name: "old", seconds: 200), process(2, name: "new", seconds: 0)], now: start + .seconds(100))
        #expect(tracker.add([process(2, name: "new", seconds: 900), process(1, name: "old", seconds: 1200)], now: start + .seconds(600)) == "old")
    }
}

@Suite struct DriveHealthTests {
    private func report(_ status: String) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: ["SMARTStatus": status], format: .xml, options: 0)
    }

    @Test func onlyAFailingDriveCounts() throws {
        #expect(DriveHealth.isFailing(report: try report("Failing")))
        #expect(!DriveHealth.isFailing(report: try report("Verified")))
        #expect(!DriveHealth.isFailing(report: try report("Not Supported")))
        #expect(!DriveHealth.isFailing(report: Data("?".utf8)))
    }
}

@Suite struct HealthAdviceCauseTests {
    private func advice(cycles: Int? = nil, capacity: Int? = nil, busy: String? = nil, heat: ProcessInfo.ThermalState = .nominal, failing: Bool = false) -> [HealthAdvice] {
        let battery = DetailMetrics.Battery(cycles: cycles, watts: nil, chargerWatts: nil, systemWatts: nil, inputWatts: nil,
                                            minutesLeft: nil, temperature: nil, voltage: nil, condition: nil)
        return HealthAdvice.evaluate(disk: nil, details: .init(cores: [], memory: nil, disk: nil, battery: battery, uptime: 0),
                                     batteryCapacity: capacity, brokenStartupItems: 0, busyProcess: busy, heat: heat, isDriveFailing: failing)
    }

    @Test func mostUrgentComesFirst() {
        #expect(advice(cycles: 1200, busy: "loop", heat: .critical, failing: true)
            == [.driveFailing, .overheating(isCritical: true), .busyProcess(name: "loop"), .manyBatteryCycles(count: 1200)])
    }

    @Test func warmIsNotAProblem() {
        #expect(advice(heat: .fair).isEmpty)
        #expect(advice(heat: .serious) == [.overheating(isCritical: false)])
    }

    @Test func aWornBatteryIsNamedOnce() {
        #expect(advice(cycles: 999).isEmpty)
        #expect(advice(cycles: 1200, capacity: 70) == [.wornBattery(capacity: 70)])
    }
}

@Suite struct PanelPlacementTests {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 700), size = CGSize(width: 380, height: 400)

    @Test func sitsUnderTheItem() {
        let origin = PanelPlacement.origin(of: size, below: CGRect(x: 300, y: 676, width: 60, height: 24), on: screen)
        #expect(origin == CGPoint(x: 300, y: 270))
    }

    @Test func staysOnItsScreen() {
        #expect(PanelPlacement.origin(of: size, below: CGRect(x: 950, y: 676, width: 40, height: 24), on: screen).x == 612)
        let left = screen.offsetBy(dx: -1000, dy: 0)
        #expect(PanelPlacement.origin(of: size, below: CGRect(x: -1010, y: 676, width: 40, height: 24), on: left).x == -992)
    }
}
