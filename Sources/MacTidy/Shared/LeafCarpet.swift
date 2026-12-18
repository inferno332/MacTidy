// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// The garden floor covered in fallen leaves. Moving the pointer over it sweeps
/// the leaves aside; they slide to a stop and stay where they were swept.
/// It redraws only while leaves move, so a still garden costs nothing.
struct LeafCarpet: View {
    /// How many leaves lie on the floor.
    let count: Int
    /// Stones, in unit coordinates of the garden, that leaves do not lie on.
    var stones: [ZenGarden.Stone] = []
    @State private var field: LeafSweep?
    @State private var pointer: CGPoint?
    @State private var motion: Task<Void, Never>?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            // Read here, in the body, so a change of the leaves redraws the canvas.
            let leaves = field?.leaves ?? []
            let palette = Zen.Palette(scheme)
            Canvas { context, _ in
                for leaf in leaves {
                    var layer = context
                    layer.translateBy(x: leaf.x, y: leaf.y)
                    layer.rotate(by: .radians(leaf.angle))
                    let shape = ZenGarden.mapleLeaf(size: leaf.size)
                    // A flat offset shadow keeps a frame of hundreds of leaves cheap.
                    var shadow = layer
                    shadow.translateBy(x: 1.2, y: 1.6)
                    shadow.fill(shape, with: .color(palette.shadow.opacity(0.7)))
                    let color = leaf.tone < 0.45 ? palette.leaf : leaf.tone < 0.8 ? palette.leafDark : palette.leafPale
                    layer.fill(shape, with: .color(color))
                    layer.stroke(shape, with: .color(palette.ink), lineWidth: 0.6)
                }
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): sweep(at: point)
                case .ended: pointer = nil
                }
            }
            // After layout, not during it, so the new leaves are drawn at once.
            .task(id: [proxy.size.width, proxy.size.height, Double(count)]) { lay(in: proxy.size) }
        }
        .accessibilityHidden(true)
        .onDisappear { motion?.cancel() }
    }

    private func lay(in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let keepouts = stones.map {
            LeafSweep.Keepout(x: $0.x * size.width, y: $0.y * size.height, radius: $0.size * size.height * 1.05)
        }
        field = LeafSweep(count: count, width: size.width, height: size.height, keepouts: keepouts)
    }

    private func sweep(at point: CGPoint) {
        let last = pointer ?? point
        pointer = point
        field?.sweep(atX: point.x, y: point.y, dx: point.x - last.x, dy: point.y - last.y, radius: 44)
        if reduceMotion {
            field?.settle()
        } else if motion == nil {
            motion = Task {
                while !Task.isCancelled, field?.isMoving == true {
                    field?.step()
                    try? await Task.sleep(for: .milliseconds(16))
                }
                motion = nil
            }
        }
    }
}
