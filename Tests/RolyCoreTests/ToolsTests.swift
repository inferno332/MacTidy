// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct ToolsTests {
    @Test func readsResponsivenessAndRatesIt() throws {
        let json = #"{"dl_throughput":2e8,"ul_throughput":1e7,"base_rtt":20.5,"responsiveness":1250}"#
        let result = try SpeedResult.parse(Data(json.utf8))
        #expect(result.responsiveness == 1250)
        #expect(result.level == .high)
        #expect(SpeedResult(download: 1, upload: 1, responsiveness: 150).level == .low)
        #expect(SpeedResult(download: 1, upload: 1, responsiveness: 500).level == .medium)
        #expect(SpeedResult(download: 1, upload: 1).level == nil)
    }

    @Test func aSavedSpeedResultComesBack() throws {
        let record = SpeedRecord(result: .init(download: 5e7, upload: 1e7, latency: 12, responsiveness: 800), network: "Wi-Fi")
        let again = try JSONDecoder().decode(SpeedRecord.self, from: JSONEncoder().encode(record))
        #expect(again == record)
    }

    @Test func restoresExactlyWhatWasThereBefore() {
        #expect(DesktopSwitches.hideCommands == [
            ["write", "com.apple.WindowManager", "StandardHideDesktopIcons", "-bool", "true"],
            ["write", "com.apple.WindowManager", "StandardHideWidgets", "-bool", "true"]])
        let before = DesktopSwitches(icons: nil, widgets: false)
        #expect(before.restoreCommands == [
            ["delete", "com.apple.WindowManager", "StandardHideDesktopIcons"],
            ["write", "com.apple.WindowManager", "StandardHideWidgets", "-bool", "false"]])
        #expect(DesktopSwitches(icons: true, widgets: nil).restoreCommands.first?.last == "true")
    }

    @Test func cleanScreenAlwaysEnds() {
        #expect(CleanScreenDuration.twoMinutes.limit == 120)
        #expect(CleanScreenDuration.untilExit.limit == CleanScreenDuration.hardLimit)
        #expect(CleanScreenDuration.allCases.allSatisfy { $0.limit > 0 && $0.limit <= CleanScreenDuration.hardLimit })
    }
}
