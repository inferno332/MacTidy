// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A page before it has results: the garden fills the page, and a paper card
/// near the bottom holds one quiet line, the action, and an optional note.
struct GardenStart<Actions: View, Note: View>: View {
    let disorder: Double
    let verse: String
    var detail: String?
    @ViewBuilder let actions: Actions
    @ViewBuilder var note: Note

    var body: some View {
        let stones: [ZenGarden.Stone] = [
            .init(x: 0.72, y: 0.36, size: 0.12),
            .init(x: 0.82, y: 0.52, size: 0.055),
            .init(x: 0.34, y: 0.42, size: 0.07),
        ]
        ZStack {
            ZenGarden(disorder: disorder, stones: stones, showsMaple: false, showsLeaves: false)
                .animation(.easeInOut(duration: 1.2), value: disorder)
            // A floor full of leaves to sweep with the pointer; fewer as the Mac gets tidier.
            LeafCarpet(count: Int(disorder * 1000), stones: stones)
            MapleCanopy()
            FallingLeaves()
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 10) {
                Text(verse).font(.title2).fontDesign(.serif).multilineTextAlignment(.center)
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 440)
                }
                HStack(spacing: 10) { actions }
                    .controlSize(.extraLarge)
                    .buttonBorderShape(.capsule)
                    .fixedSize()
                    .padding(.top, 6)
                note
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            // A card of plain paper laid on the garden.
            .background(.background, in: .rect(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
            .padding(28)
        }
    }
}

extension GardenStart where Note == EmptyView {
    init(disorder: Double, verse: String, detail: String? = nil, @ViewBuilder actions: () -> Actions) {
        self.init(disorder: disorder, verse: verse, detail: detail, actions: actions, note: { EmptyView() })
    }
}
