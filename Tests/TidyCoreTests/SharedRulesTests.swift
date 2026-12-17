// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct SharedRulesTests {
    @Test(arguments: [
        ("/a/b/c.txt", ["/a/b/c.txt", "/a/b", "/a"]), ("/a", ["/a"]), ("/", ["/"]), ("", [""]),
        ("/Tên có dấu/é", ["/Tên có dấu/é", "/Tên có dấu"]),
    ])
    func listsTheFoldersAroundAPath(_ path: String, _ expected: [String]) {
        #expect(path.pathAndFolders == expected)
    }

    @Test func ticksOnlyCertainDataWithoutACaution() {
        func data(_ reason: Leftover.Reason, _ caution: DataCaution? = nil) -> Leftover { .init(path: "/a", size: 1, reason: reason, caution: caution) }
        #expect(data(.identifier).startsTicked && data(.backgroundJob).startsTicked)
        #expect(!data(.name).startsTicked && !data(.relatedIdentifier).startsTicked && !data(.otherCopy).startsTicked)
        #expect(!data(.identifier, .large).startsTicked)
    }

    @Test func findsTheLaunchFilesAmongRemovedItems() {
        func request(_ path: String, _ purpose: PathGuard.Purpose = .leftover) -> RemovalRequest { .init(path: path, size: 1, purpose: purpose) }
        let job = "/u/Library/LaunchAgents/com.acme.helper.plist"
        #expect(StartupManager.launchFiles(in: [request(job), request("/u/Library/Preferences/com.acme.plist"), request("/u/Library/Caches/x")]) == [job])
        #expect(StartupManager.launchFiles(in: [request(job, .userFile)]).isEmpty)
    }

    @Test func removesOnlyTheUsersOwnBrokenLaunchFiles() {
        func item(_ label: String = "com.acme.helper", scope: StartupItem.Scope = .user, isMissing: Bool = true) -> StartupItem {
            .init(label: label, file: URL(filePath: "/a.plist"), program: "/x", scope: scope, isEnabled: true, isProgramMissing: isMissing)
        }
        #expect(item().isRemovable)
        #expect(!item(isMissing: false).isRemovable)
        #expect(!item(scope: .shared).isRemovable && !item(scope: .system).isRemovable)
        #expect(!item("com.jamf.management.daemon").isRemovable)
    }
}
