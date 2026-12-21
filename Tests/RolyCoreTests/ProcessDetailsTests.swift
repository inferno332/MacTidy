// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

@Suite struct ProcessDetailsTests {
    private let hidden = CommandLineRedaction.hidden

    @Test func hidesTheValueAfterASecretFlag() {
        let result = CommandLineRedaction.redact(["curl", "--token", "abc123", "--url", "x"])
        #expect(result == ["curl", "--token", hidden, "--url", "x"])
    }

    @Test func hidesTheValueInEqualsForms() {
        let result = CommandLineRedaction.redact(["--api-key=abc", "DB_PASSWORD=hunter2", "AUTH=z", "--client-secret=q", "PATH=/bin"])
        #expect(result == ["--api-key=\(hidden)", "DB_PASSWORD=\(hidden)", "AUTH=\(hidden)", "--client-secret=\(hidden)", "PATH=/bin"])
    }

    @Test func ignoresCaseAndKeepsOtherFlags() {
        let result = CommandLineRedaction.redact(["-Password", "p", "--verbose", "--name", "tool"])
        #expect(result == ["-Password", hidden, "--verbose", "--name", "tool"])
    }

    @Test func aSecretFlagBeforeAnotherFlagHidesNothingElse() {
        #expect(CommandLineRedaction.redact(["--token", "--help"]) == ["--token", "--help"])
    }

    @Test func readsThisProcess() {
        let details = ProcessDetails.read(pid: getpid())
        #expect(details.started != nil)
        #expect(details.threads ?? 0 > 0)
        #expect(!(details.command ?? "").isEmpty)
        #expect(!details.parents.isEmpty)
    }
}
