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

    @Test(arguments: [
        ("Authorization: Bearer abc==", "Authorization: ••••"),
        ("--header=X-Api-Key: abc", "--header=X-Api-Key: ••••"),
        ("Cookie: id=1", "Cookie: ••••"),
        ("postgres://me:hunter2@db.example.org/app", "postgres://me:••••@db.example.org/app"),
        ("--url=redis://:hunter2@localhost:6379", "--url=redis://:••••@localhost:6379"),
        ("https://example.org/?a=1&access_token=abc&b=2", "https://example.org/?a=1&access_token=••••&b=2"),
        ("DB_PASSWORD=http://a:b@c", "DB_PASSWORD=••••"),
    ])
    func hidesSecretsInsideAnArgument(argument: String, shown: String) {
        #expect(CommandLineRedaction.redact(["tool", argument]) == ["tool", shown])
    }

    @Test(arguments: ["Accept: text/html", "https://example.org:8080/a?b=c", "git@example.org:me/app.git", "/Users/me/keys:/data", "--port=80"])
    func leavesOtherArgumentsAlone(argument: String) {
        #expect(CommandLineRedaction.redact(["tool", argument]) == ["tool", argument])
    }

    @Test func readsThisProcess() {
        let details = ProcessDetails.read(pid: getpid())
        #expect(details.started != nil)
        #expect(details.threads ?? 0 > 0)
        #expect(!(details.command ?? "").isEmpty)
        #expect(!details.parents.isEmpty)
    }
}
