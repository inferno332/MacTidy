// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct AdminPasswordPromptTests {
    @Test(arguments: ["plain", "it's", "a \"quote\" and $HOME `ls` \\ end", "'"])
    func quotingKeepsTheTextAsItIs(text: String) async throws {
        let echoed = try await CommandRunner.run(
            URL(filePath: "/bin/sh"), ["-c", "printf %s " + AdminPasswordPrompt.shellQuoted(text)])
        #expect(String(decoding: echoed, as: UTF8.self) == text)
    }

    @Test func messageIsTheLastArgument() {
        let script = AdminPasswordPrompt.script(message: "Bob's \"Mac\"")
        #expect(script.hasPrefix("#!/bin/sh\nexec /usr/bin/osascript "))
        #expect(script.hasSuffix(" " + AdminPasswordPrompt.shellQuoted("Bob's \"Mac\"") + "\n"))
        #expect(script.contains("with hidden answer"))
    }

    @Test func helperIsPrivateToTheUser() throws {
        let sandbox = try Sandbox()
        let file = try AdminPasswordPrompt.write("#!/bin/sh\n", in: sandbox.root)
        let files = FileManager.default
        let fileMode = try files.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        let folderMode = try files.attributesOfItem(atPath: file.deletingLastPathComponent().path)[.posixPermissions] as? Int
        #expect(fileMode == 0o700)
        #expect(folderMode == 0o700)
        #expect(files.isExecutableFile(atPath: file.path))
    }
}
