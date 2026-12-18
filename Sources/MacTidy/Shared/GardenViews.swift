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
        ZenGarden(disorder: disorder, stones: [
            .init(x: 0.72, y: 0.36, size: 0.12),
            .init(x: 0.82, y: 0.52, size: 0.055),
            .init(x: 0.34, y: 0.42, size: 0.07),
        ])
        .animation(.easeInOut(duration: 1.2), value: disorder)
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

/// The top of a page with results: the number, a line about it, and the garden beside them.
struct GardenHeader<Actions: View>: View {
    let disorder: Double
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).figure(title, size: .largeTitle).lineLimit(1)
                Text(message).fontDesign(.serif).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: 8) { actions }.padding(.top, 4)
            }
            Spacer(minLength: 0)
            ZenGarden(disorder: disorder, stones: [
                .init(x: 0.66, y: 0.5, size: 0.2),
                .init(x: 0.8, y: 0.76, size: 0.09),
                .init(x: 0.18, y: 0.3, size: 0.11),
            ], showsMaple: false)
            .frame(width: 320, height: 104)
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .animation(.easeInOut(duration: 1.2), value: disorder)
        }
    }
}
