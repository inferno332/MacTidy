// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The departure station at the top of the Apps detail: the largest apps wait as parcels, sized by
/// their real size, and the selected ones stand on the platform. Clicking a parcel selects its app.
struct Departures: View {
    @Bindable var model: AppsModel

    var body: some View {
        StationScene(packages: packages, isMoving: model.isMoving, reserve: 0, tap: model.isMoving ? nil : { model.selectedIDs = [$0] })
            .frame(height: 190)
            .sceneSurface()
    }

    private var packages: [SceneItem] {
        let leaving = model.apps.filter { model.selectedIDs.contains($0.id) }.prefix(3)
        let waiting = model.apps.filter { !model.selectedIDs.contains($0.id) }
            .compactMap { app in model.size(of: app).map { (app, $0) } }
            .sorted { $0.1 > $1.1 }
            .prefix(leaving.isEmpty ? 5 : 3)
        let shown = waiting.map { ($0.0, $0.1, false) } + leaving.map { ($0, model.size(of: $0) ?? 0, true) }
        let largest = max(shown.map(\.1).max() ?? 1, 1)
        return shown.map { app, size, selected in
            SceneItem(id: app.id, title: app.displayName, detail: size > 0 ? bytes(size) : "…",
                      weight: Double(size) / Double(largest), selected: selected ? 1 : 0)
        }
    }
}
