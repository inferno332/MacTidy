// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import RolyArt

struct OfficeMoodTests {
    @Test func noReadingsMeansChecking() {
        #expect(OfficeMood.resolve(health: .unknown, strain: .memory, cpu: 99) == .checking)
    }

    @Test(arguments: [(OfficeScene.Strain.heat, OfficeMood.hot), (.memory, .crowded), (.disk, .stuffed)])
    func strainShowsAsItsScene(strain: OfficeScene.Strain, mood: OfficeMood) {
        #expect(OfficeMood.resolve(health: .advice, strain: strain, cpu: 5) == mood)
        #expect(OfficeMood.resolve(health: .serious, strain: strain, cpu: 5) == mood)
    }

    @Test func busyProcessorShowsEvenWithoutAdvice() {
        #expect(OfficeMood.resolve(health: .fine, strain: .none, cpu: 85) == .hot)
        #expect(OfficeMood.resolve(health: .fine, strain: .none, cpu: 84) == .calm)
    }

    @Test func healthDecidesTheRest() {
        #expect(OfficeMood.resolve(health: .fine, strain: .none, cpu: 10) == .calm)
        #expect(OfficeMood.resolve(health: .advice, strain: .none, cpu: 10) == .curious)
        #expect(OfficeMood.resolve(health: .serious, strain: .none, cpu: 10) == .alarmed)
    }

    @Test func everyMoodHasItsOwnReaction() {
        // The scene hops when the mood changes, so no two moods may share a trigger.
        #expect(Set(OfficeMood.allCases.map(\.rawValue)).count == OfficeMood.allCases.count)
    }
}
