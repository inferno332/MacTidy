// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The five things a Clean Up scan looks for, in the words of its start page. Each is one object in
/// the scene beside the list, so a category must always belong to exactly one.
public enum CleanScope: String, CaseIterable, Identifiable, Sendable {
    case caches, builds, leftovers, files, installers
    public var id: Self { self }

    public init(_ category: CleanCategory) {
        self = switch category {
        case .appCache, .browser, .system, .other: .caches
        case .developer, .project: .builds
        case .orphan: .leftovers
        case .duplicate, .largeFile: .files
        case .installer, .aiSession: .installers
        }
    }

    public var categories: [CleanCategory] { CleanCategory.allCases.filter { CleanScope($0) == self } }

    fileprivate var steps: Set<ScanProgress.Step> {
        switch self {
        case .caches: [.caches]
        // Mole reports developer caches with the other caches.
        case .builds: [.caches, .builds]
        case .leftovers: [.orphans]
        case .files: [.duplicates, .largeFiles]
        case .installers: [.installers, .sessions]
        }
    }
}

extension ScanProgress {
    /// True for a scan of the whole Mac, false when only one group is searched again.
    public var isFullScan: Bool { steps.count > 1 }

    /// False when this scan leaves `scope` out, as caches are without Mole.
    public func covers(_ scope: CleanScope) -> Bool { !scope.steps.isDisjoint(with: steps) }

    /// Whether every search that can add to `scope` has ended. A search that is not part of this scan adds nothing.
    public func isDone(with scope: CleanScope) -> Bool {
        scope.steps.intersection(steps).isSubset(of: finished)
    }

    /// The part the scan is waiting for now, or nil when it is done.
    public var currentScope: CleanScope? {
        switch steps.first(where: { !finished.contains($0) }) {
        case .duplicates, .largeFiles: .files
        case .installers, .sessions: .installers
        case .orphans: .leftovers
        case .caches: .caches
        case .builds: .builds
        case nil: nil
        }
    }
}
