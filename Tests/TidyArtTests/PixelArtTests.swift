// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import TidyArt

@MainActor
struct PixelArtTests {
    @Test func everyRolyPoseLoads() {
        for pose in RolyPose.allCases {
            #expect(PixelArt.roly(pose, dark: false) != nil, "Missing light sprite for \(pose.rawValue)")
            #expect(PixelArt.roly(pose, dark: true) != nil, "Missing dark sprite for \(pose.rawValue)")
        }
    }

    @Test func everyArtObjectLoads() {
        for object in ArtObject.allCases {
            #expect(PixelArt.spot(object) != nil, "Missing spot sprite for \(object.rawValue)")
            #expect(PixelArt.spotShadow(object) != nil, "Missing shadow mask for \(object.rawValue)")
        }
    }

    @Test func everyLightAndDarkOfficeMoodLoadsAndTearIsInRange() {
        for mood in OfficeMood.allCases {
            let light = PixelArt.office(mood, dark: false)
            #expect(light != nil, "Missing light office for \(mood)")
            if let light {
                #expect((0.25...0.5).contains(light.tearX), "tearX out of range for light \(mood): \(light.tearX)")
            }
            let dark = PixelArt.office(mood, dark: true)
            #expect(dark != nil, "Missing dark office for \(mood)")
            if let dark {
                #expect((0.25...0.5).contains(dark.tearX), "tearX out of range for dark \(mood): \(dark.tearX)")
            }
        }
    }
}
