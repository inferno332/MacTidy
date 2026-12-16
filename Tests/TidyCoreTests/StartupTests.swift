// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct StartupTests {
    private func plist(_ sandbox: Sandbox, label: String, program: String, disabled: Bool? = nil) throws -> URL {
        let file = try sandbox.file("\(label).plist")
        var plist: [String: Any] = ["Label": label, "ProgramArguments": [program, "-x"]]
        plist["Disabled"] = disabled
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: file)
        return file
    }

    @Test func readsStartupItems() throws {
        let sandbox = try Sandbox()
        let file = try plist(sandbox, label: "com.acme.agent", program: "/missing/tool")
        let overrides = StartupManager.parseDisabled("\t\t\"com.acme.agent\" => disabled\n\t\t\"b\" => enabled\n")
        #expect(overrides == ["com.acme.agent": true, "b": false])
        let item = try #require(StartupManager.read(file, scope: .user, overrides: overrides))
        #expect(!item.isEnabled)
        #expect(item.isProgramMissing)
        #expect(item.displayName == "com.acme.agent")
    }

    @Test func anEnableRecordWinsOverTheFile() throws {
        let sandbox = try Sandbox()
        let file = try plist(sandbox, label: "com.acme.on", program: "/bin/ls", disabled: true)
        #expect(try #require(StartupManager.read(file, scope: .user, overrides: [:])).isEnabled == false)
        #expect(try #require(StartupManager.read(file, scope: .user, overrides: ["com.acme.on": false])).isEnabled)
        #expect(try #require(StartupManager.read(file, scope: .user, overrides: ["com.acme.on": true])).isEnabled == false)
    }

    @Test func aDriveThatIsNotConnectedIsNotMissingSoftware() throws {
        let sandbox = try Sandbox()
        let offline = try plist(sandbox, label: "com.acme.drive", program: "/Volumes/NoSuchDrive-\(UUID().uuidString)/tool")
        let item = try #require(StartupManager.read(offline, scope: .user, overrides: [:]))
        #expect(item.isOnDisconnectedDisk)
        #expect(!item.isProgramMissing)
        let gone = try plist(sandbox, label: "com.acme.gone", program: "/usr/local/nowhere/tool")
        let lost = try #require(StartupManager.read(gone, scope: .user, overrides: [:]))
        #expect(lost.isProgramMissing && !lost.isOnDisconnectedDisk)
    }

    @Test func readsWhatLaunchdSaysAboutAJob() {
        let running = StartupRuntime.parse("\n\tpid = 412\n\tlast exit code = 0\n")
        #expect(running.isRunning && running.failureCode == nil)
        // It crashed once and was started again: not an error.
        #expect(StartupRuntime.parse("\n\tpid = 9\n\tlast exit code = 78\n").failureCode == nil)
        #expect(StartupRuntime.parse("\n\tlast exit code = 78\n").failureCode == 78)
        #expect(StartupRuntime.parse("\n\tlast exit code = 0\n").failureCode == nil)
        #expect(StartupRuntime.parse("\n\tlast exit code = (never exited)\n").failureCode == nil)
        #expect(StartupRuntime.notLoaded.failureCode == nil)
    }

    @Test func securitySoftwareHasNoSwitch() {
        func item(_ label: String, _ scope: StartupItem.Scope = .shared) -> StartupItem {
            StartupItem(label: label, file: URL(filePath: "/a.plist"), program: "/x", scope: scope, isEnabled: true, isProgramMissing: false)
        }
        #expect(item("com.CrowdStrike.falcond").lock == .security)
        #expect(item("com.jamf.management.daemon").canToggle == false)
        #expect(item("com.acme.helper", .system).lock == .needsAdministrator)
        #expect(item("com.acme.helper").canToggle)
    }

    @Test func searchesNameLabelAndPath() {
        let item = StartupItem(label: "com.acme.helper", file: URL(filePath: "/a.plist"),
                               program: "/Applications/Acme Pro.app/Contents/MacOS/helper",
                               scope: .user, isEnabled: true, isProgramMissing: false)
        #expect(item.matches("acme"))
        #expect(item.matches("PRO helper"))
        #expect(!item.matches("zoom"))
    }
}
