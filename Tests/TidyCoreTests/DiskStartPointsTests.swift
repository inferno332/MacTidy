// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import TidyCore

struct DiskStartPointsTests {
    @Test func recentFoldersKeepFiveNewestWithoutRepeats() {
        var recent = RecentFolders()
        for name in ["a", "b", "c", "d", "e", "f"] { recent.record("/" + name) }
        recent.record("/d")
        #expect(recent.paths == ["/d", "/f", "/e", "/c", "/b"])
    }

    @Test func percentText() {
        #expect(DiskShare.percentText(50, of: 200) == "25%")
        #expect(DiskShare.percentText(1, of: 1000) == "<1%")
        #expect(DiskShare.percentText(5, of: 0) == "0%")
    }

    @Test func unlistedNeverNegative() {
        #expect(DiskShare.unlisted(volumeUsed: 100, scanned: 70) == 30)
        #expect(DiskShare.unlisted(volumeUsed: 100, scanned: 120) == 0)
    }
}

struct BatteryConditionTests {
    @Test func mapsReportedHealth() {
        #expect(BatteryCondition(reported: "Good") == .normal)
        #expect(BatteryCondition(reported: "Poor") == .serviceRecommended)
        #expect(BatteryCondition(reported: "???") == nil)
    }
}

struct MaintenanceAdminCommandTests {
    @Test func onlyDNSOffersACommandAndItIsNotRun() {
        #expect(MaintenanceTask.dns.adminCommand == "sudo killall -HUP mDNSResponder")
        #expect(MaintenanceTask.dns.commands.allSatisfy { !$0.tool.hasSuffix("sudo") })
        #expect(MaintenanceTask.finder.adminCommand == nil)
    }
}
