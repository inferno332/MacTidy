// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

@Suite struct MenuBarLayoutTests {
    private func defaults() -> UserDefaults {
        let name = "MenuBarLayoutTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private let live = LiveMetrics(cpuPercent: 13.2, memory: .init(used: 80, total: 100), disk: nil, gpuPercent: nil,
                                   network: .init(bytesIn: 2_500_000, bytesOut: 4_000), battery: nil)

    @Test func defaultLooksLikeBefore() {
        let text = MenuBarLayout.load(from: defaults()).text(live: live, details: nil) { $0.rawValue }
        #expect(text == "13% · 80%")
    }

    @Test(arguments: [("cpu", [MenuBarMetric.cpu]), ("memory", [.memory]), ("icon", []), ("both", [.cpu, .memory])])
    func migratesOldSetting(old: String, expected: [MenuBarMetric]) {
        let store = defaults()
        store.set(old, forKey: "menuBarContent")
        #expect(MenuBarLayout.load(from: store).metrics == expected)
    }

    @Test func savedChoiceKeepsOrderAndWinsOverOldSetting() {
        let store = defaults()
        store.set("cpu", forKey: "menuBarContent")
        MenuBarLayout(metrics: [.network, .cpu], showsIcon: false, showsLabels: true).save(to: store)
        let loaded = MenuBarLayout.load(from: store)
        #expect(loaded.metrics == [.network, .cpu])
        #expect(!loaded.showsIcon && loaded.showsLabels)
    }

    @Test func allowsFourDistinctMetrics() {
        let layout = MenuBarLayout(metrics: [.cpu, .cpu, .gpu, .disk, .fan, .power])
        #expect(layout.metrics == [.cpu, .gpu, .disk, .fan])
    }

    @Test func iconStaysWhenNothingElseShows() {
        let layout = MenuBarLayout(metrics: [], showsIcon: false)
        #expect(layout.icon(isAwake: false, text: "") == .gauge)
        #expect(layout.icon(isAwake: false, text: "13%") == nil)
    }

    @Test func cupShowsWhileAwakeUnlessTurnedOff() {
        #expect(MenuBarLayout(metrics: [.cpu], showsIcon: false).icon(isAwake: true, text: "13%") == .awake)
        #expect(MenuBarLayout(metrics: [.cpu], showsAwake: false).icon(isAwake: true, text: "13%") == .gauge)
        let store = defaults()
        #expect(MenuBarLayout.load(from: store).showsAwake)
        MenuBarLayout(metrics: [.cpu], showsAwake: false).save(to: store)
        #expect(!MenuBarLayout.load(from: store).showsAwake)
    }

    @Test func sensorsAreOnlyReadWhenChosen() {
        #expect(!MenuBarLayout.standard.needsSensors)
        #expect(MenuBarLayout(metrics: [.cpu, .fan]).needsSensors)
    }

    @Test func labelsAndNetworkText() {
        let layout = MenuBarLayout(metrics: [.cpu, .network], showsLabels: true)
        #expect(layout.text(live: live, details: nil) { $0.rawValue.uppercased() } == "CPU 13% · ↓2.5M ↑4K")
    }
}
