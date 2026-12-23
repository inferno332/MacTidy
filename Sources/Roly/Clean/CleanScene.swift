// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The Clean Up scene, driven by the scan, the selection and the move to the Trash.
struct CleanScene: View {
    let model: CleanModel
    let filter: CleanFilter
    @Binding var highlighted: CleanScope?
    /// Shows the groups of a scope in the list. False when some of them were closed until now.
    let reveal: (CleanScope) -> Bool

    var body: some View {
        let isWaiting = model.isScanning || model.isMoving
        CottonPackingStage(
            box: box,
            boxLabel: label,
            items: items,
            searching: model.isScanning ? model.progress.currentScope?.spot : nil,
            isPacking: model.isMoving,
            highlighted: highlightedSpot,
            onToggle: isWaiting ? nil : { spot in
                if let scope = CleanScope(spot) { toggle(scope) }
            },
            boxHelp: movedSize == nil ? String(localized: "Scan Mac") : String(localized: "Open History"),
            onBox: boxAction
        )
    }

    private var highlightedSpot: Binding<CottonPackingStage.Spot?> {
        Binding(get: { highlighted?.spot }, set: { spot in highlighted = spot.flatMap { CleanScope($0) } })
    }

    private var movedSize: Int64? {
        guard let result = model.result, !result.moved.isEmpty else { return nil }
        return result.movedSize
    }

    private var box: PackingBox {
        if !model.selection.isEmpty { return .full }
        if model.isScanning { return .open }
        return movedSize != nil || model.items.isEmpty ? .closed : .open
    }

    private var label: SceneItem? {
        if !model.selection.isEmpty {
            return SceneItem(id: "selected", title: String(localized: "selected"), detail: bytes(model.moving.reduce(0) { $0 + $1.size }))
        }
        if model.isScanning {
            guard model.totalSize > 0 else { return nil }
            return SceneItem(id: "found", title: String(localized: "found so far"), detail: bytes(model.totalSize))
        }
        return movedSize.map { SceneItem(id: "moved", title: String(localized: "moved to the Trash"), detail: bytes($0)) }
    }

    private var items: [CottonPackingStage.Spot: SceneItem] {
        var found: [CottonPackingStage.Spot: SceneItem] = [:]
        for scope in CleanScope.allCases {
            let shown = model.items(in: scope).filter { filter.matches($0) }
            guard !shown.isEmpty else { continue }
            let free = model.selectable(in: scope, matching: filter)
            let state = GroupSelection(of: free, in: model.selection)
            found[scope.spot] = SceneItem(
                id: scope.rawValue, title: scope.shortTitle, detail: bytes(shown.reduce(0) { $0 + $1.size }),
                // Files of open apps stay behind, so the group is not all in the parcel.
                selected: state == .all && free.count == shown.count ? 1 : state == .all && !free.isEmpty ? 0.5 : state == .some ? 0.5 : 0)
        }
        return found
    }

    private var boxAction: (() -> Void)? {
        if model.isScanning || model.isMoving { return nil }
        if !model.selection.isEmpty { return nil }
        if movedSize != nil { return { PageRequest.shared.page = .history } }
        return model.hasResults ? nil : { model.scan() }
    }

    private func toggle(_ scope: CleanScope) {
        let ids = model.selectable(in: scope, matching: filter)
        // Files are never selected before the user could see them: the first click only opens the groups.
        guard reveal(scope) || GroupSelection(of: ids, in: model.selection) == .all else { return }
        model.selection = GroupSelection.toggling(ids, in: model.selection)
    }
}
