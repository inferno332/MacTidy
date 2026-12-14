// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct RemovalRequest: Sendable {
    public let path: String
    public let size: Int64
    public let purpose: PathGuard.Purpose

    public init(path: String, size: Int64, purpose: PathGuard.Purpose) {
        self.path = path
        self.size = size
        self.purpose = purpose
    }
}

public struct TrashedItem: Codable, Equatable, Sendable, Identifiable {
    public let original: URL
    public let trashed: URL
    public let size: Int64
    public var id: URL { trashed }
    /// False once the Trash was emptied. A location that may not be read
    /// counts as present, because it cannot be known.
    public var isInTrash: Bool {
        var info = stat()
        return lstat(trashed.path, &info) == 0 || errno != ENOENT
    }
}

public struct RemovalFailure: Equatable, Sendable, Identifiable {
    public let path: String
    public let reason: String
    public var id: String { path }
}

public struct RemovalResult: Sendable {
    public var moved: [TrashedItem] = []
    public var failures: [RemovalFailure] = []
    public init() {}
    public var movedSize: Int64 { moved.reduce(0) { $0 + $1.size } }
}

/// Moves files to the Trash and puts them back. Nothing here deletes a file.
public struct Trasher: Sendable {
    private let pathGuard: PathGuard
    private let protected: [String]

    public init() { self.init(pathGuard: PathGuard(), protected: ProtectedPaths().load()) }
    init(pathGuard: PathGuard, protected: [String] = []) {
        self.pathGuard = pathGuard
        // A protected folder may be reached through a link, so keep both spellings.
        self.protected = protected + protected.compactMap(PathGuard.canonical)
    }

    /// `onMove` runs right after each file, before the next one is touched.
    public func move(_ requests: [RemovalRequest], onMove: @Sendable (TrashedItem) -> Void = { _ in }) async -> RemovalResult {
        var result = RemovalResult()
        for request in requests {
            if Task.isCancelled { break }
            do {
                let url = try pathGuard.validate(request.path, for: request.purpose)
                if ProtectedPaths.blocks(url.path, protected) || ProtectedPaths.blocks(request.path, protected) { throw PathRejection.excluded }
                var trashed: NSURL?
                try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)
                if let trashed = trashed as URL? {
                    let item = TrashedItem(original: url, trashed: trashed, size: request.size)
                    onMove(item)
                    result.moved.append(item)
                }
            } catch {
                result.failures.append(.init(path: request.path, reason: error.localizedDescription))
            }
        }
        return result
    }

    /// Never overwrites: an item whose old location is in use stays in the Trash.
    public func restore(_ items: [TrashedItem]) async -> (restored: [TrashedItem], failures: [RemovalFailure]) {
        var restored: [TrashedItem] = [], failures: [RemovalFailure] = []
        for item in items {
            do {
                try FileManager.default.createDirectory(
                    at: item.original.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: item.trashed, to: item.original)
                restored.append(item)
            } catch {
                failures.append(.init(path: item.original.path, reason: error.localizedDescription))
            }
        }
        return (restored, failures)
    }
}
