// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct ToolDataTests {
    @Test(arguments: [
        ("/Users/me/.ollama/models/blobs", "Ollama"), ("/Users/me/Library/Containers/com.docker.docker", "Docker"),
        ("/Users/me/Library/Developer/CoreSimulator/Devices/A", "Simulator"),
        ("/Users/me/.ollama-notes", nil), ("/Users/me/Library/Developer", nil), ("/Users/you/.ollama", nil),
    ]) func findsTheToolThatOwnsAPath(path: String, tool: String?) {
        #expect(ToolData.at(path, home: "/Users/me")?.tool == tool)
    }

    @Test func dataOfAToolIsNotOfferedForTheTrash() {
        let path = URL.homeDirectory.path + "/.ollama/models"
        #expect(TrashRefusal.reason(for: path) == .ownedByTool("Ollama"))
    }
}
