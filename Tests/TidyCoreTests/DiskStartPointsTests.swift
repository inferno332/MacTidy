// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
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

struct MountedDriveTests {
    private func volume(_ name: String, drive: UInt64?) -> MountedVolume {
        MountedVolume(url: URL(filePath: "/Volumes/\(name)"), name: name, free: 1, total: 2, isEjectable: true, driveID: drive)
    }

    @Test func partitionsOfOneDriveStayTogether() {
        let drives = MountedDrive.group([volume("A", drive: 1), volume("B", drive: 2), volume("C", drive: 1)])
        #expect(drives.map { $0.volumes.map(\.name) } == [["A", "C"], ["B"]])
    }

    @Test func volumesWithoutAKnownDriveAreNotMixed() {
        #expect(MountedDrive.group([volume("X", drive: nil), volume("Y", drive: nil)]).count == 2)
    }

    @Test func startupVolumesShareADrive() throws {
        let root = try #require(MountedDrive.driveID(of: URL(filePath: "/")))
        #expect(MountedDrive.driveID(of: URL(filePath: "/System/Volumes/Preboot")) == root)
    }
}

struct FileAgeTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    @Test(arguments: [(1.0, FileAge.week), (20, .month), (100, .halfYear), (300, .year), (400, .older)])
    func stepsByLastUse(days: Double, age: FileAge) {
        #expect(FileAge(lastUsed: daysAgo(days), now: now) == age)
        #expect(FileAge(lastUsed: nil, now: now) == .unknown)
    }

    @Test func longestUnusedComesFirst() throws {
        let files = try MoleJSON.decode([DiskReport.Entry].self, from: Data(
            #"[{"name":"new","path":"/new","size":3},{"name":"old","path":"/old","size":2},{"name":"none","path":"/none","size":1}]"#.utf8))
        let groups = FileAge.group(files, lastUsed: ["/new": daysAgo(1), "/old": daysAgo(800)], now: now)
        #expect(groups.map(\.age) == [.older, .week, .unknown])
        #expect(groups.map { $0.files.map(\.name) } == [["old"], ["new"], ["none"]])
    }
}
