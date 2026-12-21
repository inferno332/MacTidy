// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import SwiftUI
import Testing
@testable import RolyArt

struct ReadingsTests {
    @Test func addsAndSubtractsByPosition() {
        let sum = Readings([1, 2]) + Readings([10, 20, 30])
        #expect(sum.values == [11, 22, 30])
        #expect((Readings([5, 5]) - Readings([2])).values == [3, 5])
    }

    @Test func scalesEveryValue() {
        var readings = Readings([2, 4])
        readings.scale(by: 0.5)
        #expect(readings.values == [1, 2])
        #expect(readings.magnitudeSquared == 5)
    }

    @Test func readsZeroPastTheEnd() {
        #expect(Readings([3])[4] == 0)
    }
}

struct SceneItemTests {
    private func item(_ id: String, _ weight: Double) -> SceneItem {
        SceneItem(id: id, title: id, detail: "", weight: weight)
    }

    @Test func clampsWeight() {
        #expect(item("a", 3).weight == 1)
        #expect(item("a", -1).weight == 0)
    }

    @Test func keepsAllWhenTheyFit() {
        let items = [item("a", 0.2), item("b", 1)]
        #expect(items.fitting(300, slot: 100).map(\.id) == ["a", "b"])
    }

    @Test func keepsTheLargestInTheirOrder() {
        let items = [item("a", 0.1), item("b", 1), item("c", 0.5), item("d", 0.3)]
        #expect(items.fitting(200, slot: 100).map(\.id) == ["b", "c"])
    }

    @Test func keepsOneWhenThereIsNoRoom() {
        let items = [item("a", 0.1), item("b", 1)]
        #expect(items.fitting(10, slot: 100).map(\.id) == ["b"])
    }
}

@MainActor
struct UtilitySceneRenderTests {
    @Test func allFiveUtilityScenesRenderInLightAndDark() {
        let views: [AnyView] = [
            AnyView(UpdatesDockScene(items: [.init(id: "a", title: "Xcode", detail: "16.2", weight: 0.9)], isChecking: false, isUpdating: false, hasChecked: true)),
            AnyView(StartupClockworkScene(totalCount: 8, enabledCount: 5, newCount: 1, brokenCount: 1, activeFilter: "all")),
            AnyView(MaintenanceBenchScene(runningTaskTitle: nil, completedCount: 1, findsCount: 0)),
            AnyView(ToolsBenchScene(isAwakeOn: true, driveCount: 2, isTestingSpeed: false, isOnline: true)),
            AnyView(HistoryArchiveScene(batches: [.init(id: "b", title: "Caches", detail: "1.2 GB", weight: 0.8)], isRestoring: false)),
        ]

        for scheme in [ColorScheme.light, ColorScheme.dark] {
            for view in views {
                let renderer = ImageRenderer(
                    content: view
                        .frame(width: 640, height: 120)
                        .environment(\.colorScheme, scheme)
                        .environment(\.dioramaLiveStage, false)
                )
                renderer.scale = 1
                renderer.proposedSize = ProposedViewSize(width: 640, height: 120)
                let image = renderer.cgImage
                #expect(image != nil)
                #expect((image?.width ?? 0) == 640)
                #expect((image?.height ?? 0) == 120)
            }
        }
    }
}
