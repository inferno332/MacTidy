// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct FileSizeTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    private func file(_ path: String, bytes: Int) throws -> URL {
        let file = root.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 7, count: bytes).write(to: file)
        return file
    }

    @Test func addsUpEveryFileInside() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let parts = try [file("a.bin", bytes: 300_000), file("Tên có dấu/.hidden/b", bytes: 5_000), file("empty", bytes: 0)]
        let expected = try parts.reduce(Int64(0)) {
            $0 + Int64(try $1.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize ?? 0)
        }
        #expect(expected >= 305_000)
        #expect(FileSize.allocated(at: root) == expected)
        #expect(FileSize.allocated(at: parts[0]) >= 300_000)
        #expect(FileSize.allocated(at: root.appending(path: "missing")) == 0)
    }

    @Test func doesNotFollowLinks() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let big = try file("outside/big.bin", bytes: 300_000), small = try file("inside/small.bin", bytes: 5_000)
        let inside = root.appending(path: "inside"), link = inside.appending(path: "link")
        let before = FileSize.allocated(at: inside)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: big.deletingLastPathComponent())
        #expect(before == FileSize.allocated(at: small))
        #expect(FileSize.allocated(at: inside) < before + 300_000)
        #expect(FileSize.allocated(at: link) < 300_000)
    }

    @Test func reportsEveryFolderOnce() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let files = try (1...9).map { try file("\($0)/data", bytes: $0 * 10_000) }
        let folders = files.map { $0.deletingLastPathComponent() }
        var found: [(URL, Int64)] = []
        await FileSize.measure(folders) { found.append(($0, $1)) }
        #expect(found.count == folders.count)
        #expect(Dictionary(found) { first, _ in first } == Dictionary(uniqueKeysWithValues: zip(folders, files.map(FileSize.allocated))))
        await FileSize.measure([]) { _, _ in Issue.record("Nothing to report") }
    }

    @Test func reportsNothingOnceCancelled() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let file = try file("data", bytes: 10_000)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            var count = 0
            await FileSize.measure([file, file]) { _, _ in count += 1 }
            return count
        }
        #expect(await task.value == 0)
    }
}
