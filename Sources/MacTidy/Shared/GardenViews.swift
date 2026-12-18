// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A page before it has results: the garden, two quiet lines, and one action.
struct GardenStart<Actions: View>: View {
    let disorder: Double
    let verse: String
    var detail: String?
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 22) {
            ZenGarden(disorder: disorder)
                .frame(maxWidth: 560, maxHeight: 280)
                .clipShape(.rect(cornerRadius: 18, style: .continuous))
                .animation(.easeInOut(duration: 1.2), value: disorder)
            VStack(spacing: 8) {
                Text(verse).font(.title3).fontDesign(.serif).multilineTextAlignment(.center)
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 440)
                }
            }
            HStack(spacing: 10) { actions }
                .controlSize(.extraLarge)
                .buttonBorderShape(.capsule)
                .fixedSize()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            ])
            .frame(width: 320, height: 104)
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .animation(.easeInOut(duration: 1.2), value: disorder)
        }
    }
}
