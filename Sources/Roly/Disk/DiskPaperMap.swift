// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// The folder as a collage: one torn piece of paper for each item, as large as its share of the space.
/// The list beside it uses the same colours.
struct DiskPaperMap: View {
    let model: DiskModel
    let report: DiskReport
    /// Only in the scene. Above the list there is no art, or another Roly beside it.
    let showsRoly: Bool
    @Binding var highlighted: String?
    let trash: (DiskReport.Entry) -> Void
    let preview: (DiskReport.Entry) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// More pieces than this are too small to read or click.
    private static let limit = 24

    static func color(of entry: DiskReport.Entry, rank: Int, _ scheme: ColorScheme) -> Color {
        entry.isDir ? CottonCenoteStage.mineralColor(rank: rank, dark: scheme == .dark) : .gray
    }

    var body: some View {
        let slots = Treemap.slots(for: model.entries, limit: Self.limit, smallestShare: 0.005)
        // The items that share the piece for small ones.
        let folded = Set(model.entries.lazy.filter { $0.size > 0 }.map(\.path)).subtracting(slots.map(\.id))
        let ranks = Dictionary(model.entries.enumerated().map { ($0.element.path, $0.offset) }) { first, _ in first }
        GeometryReader { area in
            let tiles = Treemap.layout(Treemap.drawnWeights(slots, smallestShare: 0.015), in: CGRect(origin: .zero, size: area.size))
            ForEach(Array(zip(slots, tiles)), id: \.0.id) { slot, tile in
                piece(slot, rank: ranks[slot.id] ?? 0, folded: folded, size: CGSize(width: max(tile.width - 4, 0), height: max(tile.height - 4, 0)))
                    .offset(x: tile.minX + 2, y: tile.minY + 2)
                    .zIndex(highlighted == slot.id ? 1 : 0)
            }
        }
        .overlay(alignment: .topLeading) { if showsRoly { roly(on: slots) } }
        .overlay {
            if slots.isEmpty { ContentUnavailableView("Empty Folder", systemImage: "folder") }
        }
        .id(report.path)
        .transition(reduceMotion ? .opacity : .asymmetric(
            insertion: .scale(scale: model.isGoingDeeper ? 0.95 : 1.05).combined(with: .opacity), removal: .opacity))
    }

    /// Roly looks at the largest item, on the free corner of its paper.
    private func roly(on slots: [Treemap.Slot]) -> some View {
        GeometryReader { area in
            if let largest = Treemap.layout(Treemap.drawnWeights(slots, smallestShare: 0.015), in: CGRect(origin: .zero, size: area.size)).first,
               largest.width > 130, largest.height > 170, let art = CottonStudioArt.rolyWithSpyglass() {
                let width = min(120, largest.width * 0.5)
                Image(decorative: art, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width)
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                    .position(x: largest.maxX - width / 2 - 10, y: largest.maxY - width / 2 - 12)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func piece(_ slot: Treemap.Slot, rank: Int, folded: Set<String>, size: CGSize) -> some View {
        switch slot {
        case .entry(let entry):
            DiskPaperTile(
                entry: entry, total: report.totalSize, growth: model.growth?.changes[entry.path],
                color: Self.color(of: entry, rank: rank, scheme), size: size,
                isSelected: model.selection.paths.contains(entry.path), highlighted: $highlighted,
                open: { if entry.isDir { highlighted = nil; model.open(entry) } else { preview(entry) } },
                trash: { trash(entry) }, preview: { preview(entry) }, toggle: { model.toggle(entry) })
        case .smaller(let count, let bytesUsed):
            // The list has a row for each of them, and this is where they all are.
            let isLit = highlighted.map(folded.contains) ?? false
            PaperPiece(color: isLit ? .gray : .clear, seed: 5, isLifted: isLit, isSelected: !folded.isDisjoint(with: model.selection.paths))
                .motion(Motion.lift, value: isLit)
                .overlay {
                    if size.width > 64, size.height > 36 {
                        VStack {
                            Text("\(count) smaller items").font(.system(size: 11, weight: .medium)).lineLimit(1)
                            Text(bytes(bytesUsed)).font(.system(size: 10.5, design: .monospaced))
                        }
                        .minimumScaleFactor(0.8)
                        .padding(6)
                    }
                }
                .frame(width: size.width, height: size.height)
                .help("\(count) smaller items, \(bytes(bytesUsed))")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(count) smaller items")
        }
    }
}

/// The desk beside the list, with room for the map.
struct DiskPaperStage<Map: View>: View {
    @ViewBuilder let map: Map
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft

    var body: some View {
        CottonPaperFill()
            .overlay { map.padding(.leading, reservedLeft + 12).padding(.trailing, 18).padding(.vertical, 18) }
    }
}

private struct DiskPaperTile: View {
    let entry: DiskReport.Entry
    let total: Int64
    let growth: Int64?
    let color: Color
    let size: CGSize
    let isSelected: Bool
    @Binding var highlighted: String?
    let open: () -> Void
    let trash: () -> Void
    let preview: () -> Void
    let toggle: () -> Void

    var body: some View {
        let isLit = highlighted == entry.path
        let seed = TornPaper.seed(for: entry.path)
        Button(action: open) {
            PaperPiece(color: color, seed: seed, isLifted: isLit, isSelected: isSelected)
                .overlay(alignment: .topLeading) { label }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: size.width, height: size.height)
        // Laid down by hand, so never quite straight.
        .rotationEffect(.degrees(min(size.width, size.height) > 70 ? Double(seed % 9) / 10 - 0.4 : 0))
        .scaleEffect(isLit ? 1.015 : 1)
        .motion(Motion.lift, value: isLit)
        .onHover { inside in
            if inside { highlighted = entry.path } else if highlighted == entry.path { highlighted = nil }
        }
        .help("\(entry.name), \(entry.sizeText), \(DiskShare.percentText(entry.size, of: total))")
        .accessibilityLabel("\(entry.name), \(entry.sizeText)")
        .contextMenu { DiskEntryMenu(entry: entry, isSelected: isSelected, open: open, trash: trash, preview: preview, toggle: toggle) }
    }

    @ViewBuilder private var label: some View {
        if size.width > 58, size.height > 34 {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.system(size: size.width > 150 && size.height > 90 ? 15 : 12.5, weight: .bold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if size.height > 50 {
                    Text(entry.sizeText).lineLimit(1).minimumScaleFactor(0.8)
                }
                if size.height > 68, total > 0 {
                    HStack(spacing: 6) {
                        Text(DiskShare.percentText(entry.size, of: total))
                        if size.width > 150, let growth, growth > 0 { Text(verbatim: "+\(bytes(growth))") }
                    }
                    .opacity(0.9)
                }
            }
            .font(.system(size: 11, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
    }
}
