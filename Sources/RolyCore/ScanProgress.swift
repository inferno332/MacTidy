// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// How far a Clean Up scan has come. The searches run at the same time; each
/// counts as one part, and Mole's cache search counts one part per section,
/// because it takes most of the time and reports each section as it starts.
public struct ScanProgress: Sendable, Equatable {
    public enum Step: Sendable, CaseIterable {
        case duplicates, largeFiles, installers, sessions, orphans, caches, builds
    }

    public let steps: [Step]
    public private(set) var finished: Set<Step> = []
    /// The cache section Mole is working on, with the sections before it done.
    public private(set) var cacheSection: String?
    private var cacheSectionsDone = 0

    public init(steps: [Step]) { self.steps = steps }

    /// The steps of a full scan. Without Mole there is no cache or build folder search.
    public static func scan(withMole: Bool, withSessions: Bool) -> ScanProgress {
        ScanProgress(steps: Step.allCases.filter { step in
            switch step {
            case .caches, .builds: withMole
            case .sessions: withSessions
            default: true
            }
        })
    }

    public mutating func finish(_ step: Step) {
        guard steps.contains(step) else { return }
        finished.insert(step)
        if step == .caches { cacheSection = nil }
    }

    /// Mole started `name`. A section never moves the count back, so a late report changes nothing.
    public mutating func startCacheSection(_ name: String) {
        guard steps.contains(.caches), !finished.contains(.caches),
              let index = Self.sections.firstIndex(of: name), index >= cacheSectionsDone else { return }
        cacheSectionsDone = index
        cacheSection = name
    }

    public var isFinished: Bool { finished.count == steps.count }

    /// From 0 to 1.
    public var fraction: Double {
        let total = steps.reduce(0) { $0 + weight($1) }
        guard total > 0 else { return 1 }
        let done = steps.reduce(0) { sum, step in
            sum + (finished.contains(step) ? weight(step) : step == .caches ? cacheSectionsDone : 0)
        }
        return min(Double(done) / Double(total), 1)
    }

    /// What the scan is waiting for. The quick searches come first, then Mole.
    public var label: String {
        guard let step = steps.first(where: { !finished.contains($0) }) else { return String(localized: "Finishing…") }
        switch step {
        case .duplicates, .largeFiles: return String(localized: "Looking for duplicates and large files…")
        case .installers: return String(localized: "Looking for installer files. If macOS asks, allow access to Downloads and Desktop…")
        case .sessions: return String(localized: "Looking for AI sessions…")
        case .orphans: return String(localized: "Looking for data from removed apps…")
        case .caches:
            guard let cacheSection else { return String(localized: "Looking for caches. This can take about a minute…") }
            return String(localized: "Looking for caches: \(Self.title(cacheSection))…")
        case .builds: return String(localized: "Looking for project build folders…")
        }
    }

    private static let sections = MolePreview.cleanSections

    private func weight(_ step: Step) -> Int { step == .caches ? Self.sections.count : 1 }

    /// Mole names its sections in English only.
    private static func title(_ section: String) -> String {
        switch section {
        case "System": String(localized: "System")
        case "User essentials": String(localized: "User essentials")
        case "App caches": String(localized: "App caches")
        case "Browsers": String(localized: "Browsers")
        case "Cloud & Office": String(localized: "Cloud & Office")
        case "Developer tools": String(localized: "Developer tools")
        case "Apps & utilities": String(localized: "Apps & utilities")
        case "Virtualization": String(localized: "Virtualization")
        case "Application Support": String(localized: "Application Support")
        case "App leftovers": String(localized: "App leftovers")
        case "Apple Silicon updates": String(localized: "Apple Silicon updates")
        case "Device backups & firmware": String(localized: "Device backups & firmware")
        case "Time Machine": String(localized: "Time Machine")
        case "Large files": String(localized: "Large files")
        case "Project artifacts": String(localized: "Project artifacts")
        default: section
        }
    }
}
