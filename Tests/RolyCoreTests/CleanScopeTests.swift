// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import RolyCore

struct CleanScopeTests {
    @Test func everyCategoryBelongsToExactlyOneScope() {
        let listed = CleanScope.allCases.flatMap(\.categories)
        #expect(listed.count == CleanCategory.allCases.count)
        #expect(Set(listed) == Set(CleanCategory.allCases))
    }

    @Test func aScopeIsDoneOnlyWhenAllItsSearchesAre() {
        var progress = ScanProgress.scan(withMole: true, withSessions: true)
        #expect(progress.isFullScan)
        #expect(progress.currentScope == .files)
        progress.finish(.duplicates)
        #expect(!progress.isDone(with: .files))
        progress.finish(.largeFiles)
        #expect(progress.isDone(with: .files))
        #expect(progress.currentScope == .installers)
        progress.finish(.builds)
        #expect(!progress.isDone(with: .builds))
        progress.finish(.caches)
        #expect(progress.isDone(with: .builds) && progress.isDone(with: .caches))
        for step in ScanProgress.Step.allCases { progress.finish(step) }
        #expect(progress.currentScope == nil)
    }

    @Test func aSearchThatIsNotPartOfTheScanDoesNotHoldItUp() {
        var progress = ScanProgress.scan(withMole: false, withSessions: false)
        #expect(!progress.covers(.caches) && !progress.covers(.builds))
        #expect(progress.covers(.files) && progress.covers(.installers))
        progress.finish(.installers)
        #expect(progress.isDone(with: .installers))
        #expect(!ScanProgress(steps: [.sessions]).isFullScan)
    }
}
