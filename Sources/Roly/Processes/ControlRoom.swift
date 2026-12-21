// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Full-bleed 16-bit Boiler Control Room showing the four busiest apps as live steam boilers
/// tended by Volt the frog engineer and Roly. Clicking a boiler filters the process table below
/// to that app (clicking it again clears the filter).
struct ControlRoom: View {
    let model: ProcessesModel
    var activeName: String = ""
    var onSelect: ((String) -> Void)? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let busiest = Array(model.groups.sorted { $0.cpu > $1.cpu }.prefix(4))
        let maxMem = max(busiest.map(\.memory).max() ?? 1, 1)
        let machines = busiest.map { group in
            SceneItem(
                id: group.name,
                title: group.name,
                detail: "\(Int(group.cpu.rounded()))% · \(bytes(group.memory))",
                weight: min(max(group.cpu / 100.0, 0), 1),
                selected: activeName.caseInsensitiveCompare(group.name) == .orderedSame ? 1 : 0,
                extra: Double(group.memory) / Double(maxMem)
            )
        }

        ControlRoomScene(
            machines: machines,
            reserve: 0,
            activeID: busiest.first { $0.name.caseInsensitiveCompare(activeName) == .orderedSame }?.name,
            tap: onSelect
        )
        .frame(height: 194)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
        }
    }
}
