// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A label on something in a scene, placed as a fraction of the picture.
struct SceneLabel: Identifiable {
    let item: SceneItem
    let anchor: UnitPoint
    let action: () -> Void
    var id: String { item.id }
}

/// Labels that light up under the pointer and act on a click. They stay clear of the page beside the scene.
struct SceneLabels: View {
    let labels: [SceneLabel]
    /// Where the picture is drawn.
    let rect: CGRect
    @Binding var highlighted: String?
    @Environment(\.cottonReservedLeftWidth) private var reservedLeft
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(labels) { label in
                    Button(action: label.action) { SceneTag(item: label.item, isHighlighted: highlighted == label.id) }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .help(label.item.hint)
                        .accessibilityAddTraits(label.item.selected > 0 ? .isSelected : [])
                        .onHover { isInside in
                            if isInside { highlighted = label.id } else if highlighted == label.id { highlighted = nil }
                        }
                        .position(position(of: label.anchor, in: geo.size))
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: reduceMotion ? 0.15 : 0.3), value: labels.map(\.id))
        }
        .onDisappear { highlighted = nil }
    }

    private func position(of anchor: UnitPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: min(size.width - 56, max(reservedLeft + 56, rect.minX + rect.width * anchor.x)),
            y: min(size.height - 22, max(22, rect.minY + rect.height * anchor.y))
        )
    }
}
