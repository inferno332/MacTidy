// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// What the pointer is on, shared by a paper map and the list beside it.
@MainActor @Observable
final class MapFocus {
    var highlighted: String?
    /// The colour of each item on the map, so its row can wear the same one.
    var colors: [String: Color] = [:]
}

/// One torn piece of paper that stands for a number.
struct MapPiece: Identifiable {
    let id: String
    let title: String
    let detail: String
    var share: String?
    let weight: Double
    /// Nil is plain paper, for what nothing uses.
    let color: Color?
    var help: String?
    var canOpen = true
}

/// Pieces of paper as large as their share. The caller keeps their order steady.
struct PaperPieces<Actions: View>: View {
    let pieces: [MapPiece]
    let focus: MapFocus
    /// The piece Roly looks at, when it has room for him.
    let rolyOn: String?
    let open: (String) -> Void
    @ViewBuilder let actions: (String) -> Actions

    /// Smaller pieces could not be seen or clicked.
    private static var smallestShare: Double { 0.03 }

    var body: some View {
        GeometryReader { area in
            let shown = pieces.filter { $0.weight > 0 }
            let total = shown.reduce(0) { $0 + $1.weight }
            let smallest = total * Self.smallestShare
            let tiles = Treemap.layout(shown.map { max($0.weight, smallest) }, in: CGRect(origin: .zero, size: area.size))
            ForEach(Array(zip(shown, tiles)), id: \.0.id) { piece, tile in
                tileView(piece, size: CGSize(width: max(tile.width - 4, 0), height: max(tile.height - 4, 0)))
                    .offset(x: tile.minX + 2, y: tile.minY + 2)
                    .zIndex(focus.highlighted == piece.id ? 1 : 0)
                    .transition(.opacity)
            }
            // Only the numbers move the pieces. A resized window takes them along at once.
            .movement(Motion.settle, value: shown.map { "\($0.id) \(Int(($0.weight / max(total, 1) * 200).rounded()))" })
        }
    }

    private func tileView(_ piece: MapPiece, size: CGSize) -> some View {
        let isLit = focus.highlighted == piece.id
        let seed = TornPaper.seed(for: piece.id)
        return Button { open(piece.id) } label: {
            PaperPiece(color: piece.color ?? .clear, seed: seed, isLifted: isLit && piece.canOpen)
                .overlay(alignment: .bottomTrailing) { if piece.id == rolyOn { roly(in: size) } }
                .overlay(alignment: .topLeading) { label(piece, size: size) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .allowsHitTesting(piece.canOpen)
        .frame(width: size.width, height: size.height)
        // Laid down by hand, so never quite straight.
        .rotationEffect(.degrees(min(size.width, size.height) > 70 ? Double(seed % 9) / 10 - 0.4 : 0))
        .scaleEffect(isLit && piece.canOpen ? 1.015 : 1)
        .motion(Motion.lift, value: isLit)
        .onHover { inside in
            if inside { focus.highlighted = piece.id } else if focus.highlighted == piece.id { focus.highlighted = nil }
        }
        .help(piece.help ?? "\(piece.title), \(piece.detail)")
        .accessibilityLabel("\(piece.title), \(piece.detail)")
        .contextMenu { actions(piece.id) }
    }

    @ViewBuilder private func label(_ piece: MapPiece, size: CGSize) -> some View {
        if size.width > 52, size.height > 32 {
            VStack(alignment: .leading, spacing: 2) {
                Text(piece.title)
                    .font(.system(size: size.width > 150 && size.height > 90 ? 15 : 12, weight: .bold))
                    .lineLimit(size.width < 110 && size.height > 84 && piece.title.contains(" ") ? 2 : 1)
                    .minimumScaleFactor(0.8)
                    .truncationMode(.tail)
                if size.height > 48 { Text(piece.detail).lineLimit(1).minimumScaleFactor(0.75) }
                if size.height > 72, let share = piece.share { Text(share).opacity(0.9) }
            }
            .font(.system(size: 11, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
        }
    }

    @ViewBuilder private func roly(in size: CGSize) -> some View {
        if size.width > 120, size.height > 130, let art = CottonStudioArt.rolyWithSpyglass() {
            Image(decorative: art, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(width: min(120, size.width * 0.5))
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                .padding(10)
                .accessibilityHidden(true)
        }
    }
}
