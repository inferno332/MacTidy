// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import Testing
@testable import RolyArt

struct DioramaLayoutTests {
    @Test func crateStackCountFollowsRealMemoryPercent() {
        #expect(DioramaLayout.crateStackCount(memoryPercent: 0) == 1)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 18) == 1)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 40) == 2)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 60) == 3)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 80) == 4)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 95) == 5)
        #expect(DioramaLayout.crateStackCount(memoryPercent: 140) == 5)
        #expect(DioramaLayout.crateStackCount(memoryPercent: .nan) == 1)
    }

    @Test func crateLeanGrowsWhenMemoryTight() {
        let calm = DioramaLayout.crateLeanDegrees(memoryPercent: 50, isTight: false)
        let warm = DioramaLayout.crateLeanDegrees(memoryPercent: 85, isTight: false)
        let tight = DioramaLayout.crateLeanDegrees(memoryPercent: 85, isTight: true)
        #expect(calm == 0)
        #expect(warm > 0)
        #expect(tight > warm)
    }

    @Test func slotsDistributeEvenlyAndHandleEmpty() {
        #expect(DioramaLayout.slots(count: 0, minX: 0, maxX: 400).isEmpty)
        #expect(DioramaLayout.slots(count: 3, minX: 100, maxX: 100).isEmpty)
        let xs = DioramaLayout.slots(count: 4, minX: 100, maxX: 500)
        #expect(xs == [150, 250, 350, 450])
    }

    @Test func hitIndexSelectsClosestCenterWithinHalfWidth() {
        let centers: [CGFloat] = [100, 200, 300]
        #expect(DioramaLayout.hitIndex(at: 112, centers: centers, halfWidth: 30) == 0)
        #expect(DioramaLayout.hitIndex(at: 195, centers: centers, halfWidth: 30) == 1)
        #expect(DioramaLayout.hitIndex(at: 250, centers: centers, halfWidth: 30) == nil)
        #expect(DioramaLayout.hitIndex(at: 100, centers: centers, halfWidth: 0) == nil)
    }

    @Test func boilerNeedleSweepsFullRangeAndClamps() {
        #expect(DioramaLayout.boilerNeedleDegrees(cpuFraction: 0) == -130)
        #expect(DioramaLayout.boilerNeedleDegrees(cpuFraction: 0.5) == 0)
        #expect(DioramaLayout.boilerNeedleDegrees(cpuFraction: 1) == 130)
        #expect(DioramaLayout.boilerNeedleDegrees(cpuFraction: 2.5) == 130)
        #expect(DioramaLayout.boilerNeedleDegrees(cpuFraction: -0.5) == -130)
    }

    @Test func clampedTagXStaysInsideContainerBounds() {
        #expect(DioramaLayout.clampedTagX(5, tagWidth: 100, in: 500, margin: 10) == 60)
        #expect(DioramaLayout.clampedTagX(495, tagWidth: 100, in: 500, margin: 10) == 440)
        #expect(DioramaLayout.clampedTagX(250, tagWidth: 100, in: 500, margin: 10) == 250)
    }

    @Test func officeGeometryKeepsFloorStrictlyRightOfTearAcrossWidths() {
        for (w, h, reserve) in [(CGFloat(1080), CGFloat(274), CGFloat(460)), (1440, 274, 460), (680, 152, 240)] {
            let g = DioramaLayout.officeGeometry(width: w, height: h, reserve: reserve)
            #expect(g.tearEdgeX >= reserve - 0.5)
            #expect(g.floorLeftX > g.tearEdgeX)
            #expect(g.floorLeftX < w)
            #expect(g.floorY > h * 0.65 && g.floorY < h)
            #expect(g.propScale >= 0.45 && g.propScale <= 1.0)
        }
    }

    @Test func stationGeometryElevatesPlatformAboveWaitingFloor() {
        let g = DioramaLayout.stationGeometry(width: 740, height: 196)
        #expect(g.platformY < g.floorY)
        #expect(g.platformStepX > 0 && g.platformStepX < 740)
        #expect(g.mainOriginX >= 0)
        #expect(g.bayW > 0)
    }
}
