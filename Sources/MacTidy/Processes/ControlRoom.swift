// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt
import TidyCore

/// The four busiest apps as machines in the control room. Each dial reads the app's real CPU
/// (a full dial is one busy core), each tank its memory against the largest shown.
struct ControlRoom: View {
    let model: ProcessesModel

    var body: some View {
        let busiest = Array(model.groups.sorted { $0.cpu > $1.cpu }.prefix(4))
        let largest = max(busiest.map(\.memory).max() ?? 1, 1)
        ControlRoomScene(machines: busiest.map { group in
            SceneItem(id: group.id, title: group.name,
                      detail: "\(Int(group.cpu.rounded()))% · \(bytes(group.memory))",
                      weight: min(group.cpu / 100, 1), extra: Double(group.memory) / Double(largest))
        })
        .frame(height: 180)
        .sceneSurface()
    }
}
