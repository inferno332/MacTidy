// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore
import Testing

struct MeasureIsolationTests {
    /// The apps page crashed when sizes arrived on another thread while it was drawing.
    @Test @MainActor func sizesArriveOnTheMainThreadOfAMainActorCaller() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = (0..<40).map { folder.appending(path: "\($0)") }
        for file in files { try Data("x".utf8).write(to: file) }

        var onMain: [Bool] = []
        await FileSize.measure(files) { _, _ in onMain.append(pthread_main_np() != 0) }

        #expect(onMain.count == files.count)
        #expect(onMain.allSatisfy { $0 })
    }
}
