// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Apps as pieces of paper, as large as the memory or processor time they take right now.
struct UsageMap: View {
    enum Measure: Hashable { case memory, cpu }
    let model: ProcessesModel
    let startup: [StartupItem]
    let measure: Measure
    let focus: MapFocus
    /// Shows the app in the list.
    let reveal: (ProcessGroup.ID) -> Void
    /// Shows everything the map has no piece for. Nil where the whole list is already there.
    var openOthers: (() -> Void)?

    /// One for each paper colour.
    private static let limit = 6
    private static let others = "\u{0}others", free = "\u{0}free"

    @State private var steady = SteadySlices(limit: limit)
    /// The apps above with the rest and the free part, in the order they lie on the desk.
    @State private var desk = SteadySlices(limit: limit + 2)
    /// The last reading of each piece. The sizes on the desk follow only when the eye could tell.
    @State private var latest: [String: Double] = [:]
    /// Nothing moves while the pointer is on the map, so a click lands on what the user sees.
    @State private var isPointerInside = false
    @State private var request: StopRequest?
    @State private var explained: ProcessGroup?
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let groups = Dictionary(model.groups.map { ($0.id, $0) }) { first, _ in first }
        PaperPieces(pieces: pieces(groups), focus: focus, rolyOn: steady.slices.first?.id, open: { if $0 == Self.others { openOthers?() } else { reveal($0) } }) { id in
            if let group = groups[id] {
                Button("Show in List", systemImage: "list.bullet") { reveal(id) }
                ProcessMenu(group: group, showReason: { explained = group }) {
                    request = .init(name: group.name, process: group.main, force: $0)
                }
            }
        }
        .onHover { inside in
            isPointerInside = inside
            if !inside { arrange() }
        }
        .onChange(of: model.readings, initial: true) { if !isPointerInside { arrange() } }
        .onChange(of: measure) {
            steady = SteadySlices(limit: Self.limit)
            desk = SteadySlices(limit: Self.limit + 2)
            arrange()
        }
        .onChange(of: scheme) { tint() }
        // Without a map the colours in the list would stand for nothing.
        .onDisappear { focus.colors = [:] }
        .stopConfirmation($request, model: model)
        .popover(item: $explained, arrowEdge: .leading) { ProcessReason(group: $0, startup: startup).paperPopover() }
    }

    private func value(_ group: ProcessGroup) -> Double { measure == .memory ? Double(group.memory) : group.cpu }

    private func arrange() {
        steady.update(Dictionary(model.groups.map { ($0.id, value($0)) }) { first, _ in first })
        var weights = Dictionary(steady.slices.map { ($0.id, $0.weight) }) { first, _ in first }
        let shown = weights.values.reduce(0, +)
        switch measure {
        case .memory:
            // The whole desk is the memory of this Mac.
            let memory = live.metrics?.memory
            weights[Self.others] = max(Double(memory?.used ?? 0) - shown, 0)
            weights[Self.free] = Double(memory?.free ?? 0)
        case .cpu:
            weights[Self.others] = max(model.groups.reduce(0) { $0 + $1.cpu } - shown, 0)
        }
        latest = weights
        if desk.differs(from: weights, by: 0.01) { desk.update(weights) }
        tint()
    }

    private func tint() {
        let colors = Dictionary(steady.slices.map { ($0.id, color($0.color)) }) { first, _ in first }
        if focus.colors != colors { focus.colors = colors }
    }

    private func color(_ index: Int) -> Color { CottonCenoteStage.mineralColor(rank: index, dark: scheme == .dark) }

    private func pieces(_ groups: [String: ProcessGroup]) -> [MapPiece] {
        let total = Double(live.metrics?.memory?.total ?? 0)
        return desk.slices.map { slice in
            let rest = latest[slice.id] ?? slice.weight
            return piece(slice, rest: rest, groups: groups, total: total)
        }
    }

    private func piece(_ slice: SteadySlices.Slice, rest: Double, groups: [String: ProcessGroup], total: Double) -> MapPiece {
        switch slice.id {
        case Self.others:
            MapPiece(id: slice.id, title: measure == .memory ? String(localized: "Others and macOS") : String(localized: "Others"),
                     detail: text(rest), share: share(rest, of: total), weight: slice.weight, color: .gray, canOpen: openOthers != nil)
        case Self.free:
            MapPiece(id: slice.id, title: String(localized: "Free"), detail: text(rest), share: share(rest, of: total),
                     weight: slice.weight, color: nil, canOpen: false)
        default:
            // The size waits for the pointer to leave; the number does not.
            MapPiece(id: slice.id, title: groups[slice.id]?.name ?? "–", detail: text(groups[slice.id].map(value) ?? 0),
                     share: share(groups[slice.id].map(value) ?? 0, of: total), weight: slice.weight,
                     color: focus.colors[slice.id] ?? .gray, canOpen: groups[slice.id] != nil)
        }
    }

    private func text(_ value: Double) -> String {
        measure == .memory ? shortMemory(Int64(value)) : "\(value.formatted(.number.precision(.fractionLength(value < 10 ? 1 : 0))))%"
    }

    private func share(_ value: Double, of total: Double) -> String? {
        measure == .memory && total > 0 ? DiskShare.percentText(Int64(value), of: Int64(total)) : nil
    }
}
