// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct DeveloperToolsAppTests {
    @Test func withoutAChoiceXcodeInApplicationsCounts() {
        let none = "/nonexistent/\(UUID().uuidString)"
        #expect(AppCatalog.providesDeveloperTools(URL(filePath: "/Applications/Xcode.app"), link: none))
        #expect(!AppCatalog.providesDeveloperTools(URL(filePath: "/Applications/Xcode-beta.app"), link: none))
    }

    @Test func aChosenFolderWins() throws {
        let link = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "/Applications/Xcode-beta.app/Contents/Developer")
        defer { try? FileManager.default.removeItem(at: link) }
        #expect(AppCatalog.providesDeveloperTools(URL(filePath: "/Applications/Xcode-beta.app"), link: link.path))
        #expect(!AppCatalog.providesDeveloperTools(URL(filePath: "/Applications/Xcode.app"), link: link.path))
    }
}
