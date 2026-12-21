// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Full-bleed 16-bit warehouse diorama for the scanned folder: its six largest items stand as
/// wooden crates (folders) and glass canisters (files) sized by real bytes, watched by Ottilie
/// and Roly. Clicking a crate opens that folder; clicking a canister toggles selecting it.
struct Warehouse: View {
    @Bindable var model: DiskModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shown = Array(model.entries.sorted { $0.size > $1.size }.prefix(6))
        let largest = max(shown.first?.size ?? 1, 1)
        WarehouseScene(containers: shown.map { entry in
            SceneItem(id: entry.path, title: entry.name, detail: bytes(entry.size), weight: Double(entry.size) / Double(largest),
                      selected: model.selection.paths.contains(entry.path) ? 1 : 0, extra: entry.isDir ? 1 : 0)
        }, isScanning: model.isScanning, reserve: 0) { path in
            guard !model.isMoving, let entry = shown.first(where: { $0.path == path }) else { return }
            if entry.isDir { model.open(entry) } else { model.toggle(entry) }
        }
        .dioramaQuietStage()
        .frame(height: 110)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
        }
    }
}
