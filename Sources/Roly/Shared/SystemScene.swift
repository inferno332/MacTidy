// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The scene beside Startup Items, Maintenance and Tools. The switches stand for the startup items,
/// the dial for the network speed and the cup for Keep Mac Awake.
struct SystemScene: View {
    let startup: StartupModel
    @Binding var page: Page
    var isBusy = false
    /// On Startup Items the switches filter the list instead of opening the page.
    var showsOnlyEnabled: Binding<Bool>?
    @Environment(ToolsModel.self) private var tools
    @Environment(LiveModel.self) private var live

    var body: some View {
        CottonSystemStage(isActiveGlow: isBusy || tools.isTestingSpeed || tools.awake.isOn, labels: labels, onSelect: select)
            .task { if startup.items.isEmpty, !startup.isLoading { await startup.load() } }
    }

    private var labels: [SystemPart: SceneItem] {
        let enabled = startup.items.count(where: \.isEnabled)
        return [
            .switches: SceneItem(
                id: "startup",
                title: Page.startup.title,
                detail: startup.items.isEmpty ? "" : String(localized: "\(enabled) on"),
                selected: showsOnlyEnabled?.wrappedValue == true ? 1 : 0
            ),
            .dial: SceneItem(id: "speed", title: String(localized: "Network speed"), detail: speed, hint: page == .tools ? speedHint : ""),
            .cup: SceneItem(
                id: "awake",
                title: String(localized: "Keep Mac Awake"),
                detail: tools.awake.isOn ? String(localized: "On") : String(localized: "Off"),
                selected: tools.awake.isOn ? 1 : 0,
                hint: page == .tools ? awakeHint : ""
            ),
        ]
    }

    private var speed: String {
        if tools.isTestingSpeed { return "…" }
        guard let record = tools.speed else { return "" }
        return (record.result.download / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) + " Mbps"
    }

    private var speedHint: String {
        if tools.isTestingSpeed { return "" }
        return tools.speed == nil ? String(localized: "Measure") : String(localized: "Measure Again")
    }

    private var awakeHint: String {
        tools.awake.isOn ? String(localized: "Turn Off") : String(localized: "Until I Turn It Off")
    }

    /// Opens the page a thing belongs to. On that page it does the same as the control there.
    private func select(_ part: SystemPart) {
        switch part {
        case .switches:
            if let showsOnlyEnabled { showsOnlyEnabled.wrappedValue.toggle() } else { page = .startup }
        case .dial:
            if page == .tools { tools.startSpeedTest(network: live.connection) } else { page = .tools }
        case .cup:
            if page != .tools { page = .tools } else if tools.awake.isOn { tools.awake.stop() } else { tools.awake.start(minutes: nil) }
        }
    }
}
