// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

/// The packing scene for several selected apps: they are in the parcel, next to the largest of the others.
struct Departures: View {
    @Bindable var model: AppsModel

    var body: some View {
        CottonKnollingStage(parcels: packages, box: .full, boxLabel: .packed(size: model.plan.size), isPacking: model.isMoving) { id in
            guard !model.isMoving else { return }
            if NSEvent.modifierFlags.contains(.command) {
                if model.selectedIDs.contains(id) {
                    model.selectedIDs.remove(id)
                } else {
                    model.selectedIDs.insert(id)
                }
            } else {
                model.selectedIDs = [id]
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var packages: [SceneItem] {
        let leaving = model.apps.filter { model.selectedIDs.contains($0.id) }.prefix(4)
        let waiting = model.apps.filter { !model.selectedIDs.contains($0.id) }
            .compactMap { app in model.size(of: app).map { (app, $0) } }
            .sorted { $0.1 > $1.1 }
            .prefix(leaving.isEmpty ? 4 : max(0, 4 - leaving.count))
        let shown = leaving.map { ($0, model.size(of: $0) ?? 0, true) } + waiting.map { ($0.0, $0.1, false) }
        let largest = max(shown.map(\.1).max() ?? 1, 1)
        return shown.map { app, size, selected in
            SceneItem(
                id: app.id,
                title: app.displayName,
                detail: size > 0 ? bytes(size) : "",
                weight: Double(size) / Double(largest),
                selected: selected ? 1 : 0
            )
        }
    }
}
