// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The folders opened on the Disk page, with Finder-style back, forward and up.
public struct FolderTrail: Equatable, Sendable {
    public private(set) var folders: [URL]
    private var ahead: [URL] = []

    public init(root: URL) { folders = [root] }

    public var current: URL { folders[folders.count - 1] }
    public var canGoBack: Bool { folders.count > 1 }
    public var canGoForward: Bool { !ahead.isEmpty }

    public mutating func open(_ folder: URL) {
        folders.append(folder)
        ahead = []
    }

    public mutating func back() {
        guard canGoBack else { return }
        ahead.append(folders.removeLast())
    }

    public mutating func forward() {
        guard let next = ahead.popLast() else { return }
        folders.append(next)
    }

    /// Going up is a new move, so there is nothing to go forward to afterwards.
    public mutating func go(to index: Int) {
        guard folders.indices.contains(index), index < folders.count - 1 else { return }
        folders = Array(folders.prefix(index + 1))
        ahead = []
    }

    public mutating func up() { go(to: folders.count - 2) }

    /// A long path shows its first folder and the last two; the ones between go into a menu.
    public static func levels(count: Int, limit: Int = 5) -> (before: Range<Int>, hidden: Range<Int>, after: Range<Int>) {
        guard count > limit else { return (0..<count, 0..<0, count..<count) }
        return (0..<1, 1..<(count - 2), (count - 2)..<count)
    }
}
