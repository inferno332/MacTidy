// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyArt
import TidyCore

/// The folder on screen as a warehouse: its six largest items as containers sized by their real share.
/// Clicking a crate opens that folder; clicking a drum (a file) picks it. Nothing moves from here.
struct Warehouse: View {
    @Bindable var model: DiskModel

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
        .frame(height: 180)
        .sceneSurface()
        .padding(.horizontal, 20)
    }
}
