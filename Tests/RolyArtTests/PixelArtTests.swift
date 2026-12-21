// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import Testing
@testable import RolyArt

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
                #expect(alpha(of: light.image, x: 10, y: light.image.height / 2) == 0, "Expected seamless transparent left margin for light \(mood)")
            }
            let dark = PixelArt.office(mood, dark: true)
            #expect(dark != nil, "Missing dark office for \(mood)")
            if let dark {
                #expect((0.25...0.5).contains(dark.tearX), "tearX out of range for dark \(mood): \(dark.tearX)")
                #expect(alpha(of: dark.image, x: 10, y: dark.image.height / 2) == 0, "Expected seamless transparent left margin for dark \(mood)")
            }
        }
    }

    @Test func everyDioramaRoomLoadsInLightAndDark() {
        for room in DioramaRoom.allCases {
            let light = PixelArt.room(room, dark: false)
            let dark = PixelArt.room(room, dark: true)
            #expect(light != nil, "Missing light room backdrop for \(room.rawValue)")
            #expect(dark != nil, "Missing dark room backdrop for \(room.rawValue)")
            if room == .office, let light, let dark {
                #expect(alpha(of: light, x: 10, y: light.height / 2) == 0, "Expected seamless left margin on room-office-light")
                #expect(alpha(of: dark, x: 10, y: dark.height / 2) == 0, "Expected seamless left margin on room-office-dark")
            }
        }
    }

    @Test func everyCastMemberAndPropLoadsInLightAndDark() {
        for member in CastMember.allCases {
            #expect(PixelArt.cast(member, dark: false) != nil, "Missing light cast sprite for \(member.rawValue)")
            #expect(PixelArt.cast(member, dark: true) != nil, "Missing dark cast sprite for \(member.rawValue)")
        }
        for prop in DioramaProp.allCases {
            #expect(PixelArt.prop(prop, dark: false) != nil, "Missing light prop sprite for \(prop.rawValue)")
            #expect(PixelArt.prop(prop, dark: true) != nil, "Missing dark prop sprite for \(prop.rawValue)")
        }
    }

    @Test func multiFrameAnimationTexturesLoadInLightAndDark() {
        for dark in [false, true] {
            #expect(PixelArt.rolyWalkTextures(dark: dark).count == 4)
            #expect(PixelArt.rolyRollTextures(dark: dark).count == 4)
            #expect(PixelArt.rolyPoseTextures(.idle, dark: dark).count == 2)
            #expect(PixelArt.rolyPoseTextures(.worried, dark: dark).count == 2)
            #expect(PixelArt.rolyPoseTextures(.working, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.halIdle, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.halWaving, dark: dark).count == 4)
            #expect(PixelArt.castTextures(.voltCalm, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.voltAlarmed, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.ottilieIdle, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.ottilieSearching, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.critterFuzz, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.critterScrap, dark: dark).count == 2)
            #expect(PixelArt.castTextures(.critterCrumb, dark: dark).count == 2)
            #expect(PixelArt.flagTextures(dark: dark).count == 2)
            #expect(PixelArt.rolyFrames(.idle, dark: dark).count == 2)
            #expect(PixelArt.rolyFrames(.worried, dark: dark).count == 2)
            #expect(PixelArt.rolyFrames(.working, dark: dark).count == 2)
        }
    }

    @Test func proceduralEmoteAndUtilityPropTexturesLoadInLightAndDark() {
        for dark in [false, true] {
            for emote in BaseDioramaSKScene.PixelEmote.allCases {
                let tex = BaseDioramaSKScene.emoteTexture(emote, dark: dark)
                #expect(tex.size().width > 0 && tex.size().height > 0)
            }
            for tex in [
                BaseDioramaSKScene.postalSignTexture(dark: dark),
                BaseDioramaSKScene.relayPanelTexture(dark: dark),
                BaseDioramaSKScene.brassCogTexture(dark: dark, teeth: 8),
                BaseDioramaSKScene.coffeeMugTexture(dark: dark, warm: true),
                BaseDioramaSKScene.coffeeMugTexture(dark: dark, warm: false),
                BaseDioramaSKScene.signalMastTexture(dark: dark, online: true),
                BaseDioramaSKScene.signalMastTexture(dark: dark, online: false),
            ] {
                #expect(tex.size().width > 0 && tex.size().height > 0)
            }
        }
    }

    private func alpha(of image: CGImage, x: Int, y: Int) -> UInt8 {
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: &pixel, width: 1, height: 1,
                bitsPerComponent: 8, bytesPerRow: 4, space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
              ) else { return 255 }
        ctx.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return pixel[3]
    }
}
