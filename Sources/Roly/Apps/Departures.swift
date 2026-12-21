// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Full-bleed 16-bit departure station at the top of the Apps detail: the largest apps wait on the
/// wooden floor as suitcases sized by their real bytes, and selected apps stand on the raised
/// departure platform while Hal the heron porter waves his flag. Click selects; ⌘-click toggles batch.
struct Departures: View {
    @Bindable var model: AppsModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        StationScene(packages: packages, isMoving: model.isMoving, reserve: 0) { id, commandPressed in
            guard !model.isMoving else { return }
            if commandPressed {
                if model.selectedIDs.contains(id) {
                    model.selectedIDs.remove(id)
                } else {
                    model.selectedIDs.insert(id)
                }
            } else {
                model.selectedIDs = [id]
            }
        }
        .dioramaQuietStage()
        .frame(height: 112)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
        }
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
