// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Places the things a page's scene draws (fish, plants, lanterns, terraces) in
/// a band: in the given order from left to right, apart from each other, each
/// sized by its weight, and clear of a margin on both sides.
public enum SceneSlots {
    public struct Slot: Equatable, Sendable {
        public let x: Double, y: Double, radius: Double
        public init(x: Double, y: Double, radius: Double) {
            self.x = x
            self.y = y
            self.radius = radius
        }
    }

    /// One slot per weight. The largest weight gets `largest` as its radius, and
    /// none is smaller than `smallest`; all of them shrink together when the row is too full.
    public static func row(weights: [Double], width: Double, height: Double, margin: Double = 0,
                           smallest: Double, largest: Double, baseline: Double = 0.6) -> [Slot] {
        guard !weights.isEmpty, width > 2 * margin, height > 0 else { return [] }
        let top = weights.max() ?? 0
        var radii = weights.map { weight in
            top > 0 ? smallest + (largest - smallest) * (max(weight, 0) / top).squareRoot() : smallest
        }
        let room = width - 2 * margin
        let needed = radii.reduce(0) { $0 + 2 * $1 }
        if needed > room { radii = radii.map { $0 * room / needed } }
        let gap = (room - radii.reduce(0) { $0 + 2 * $1 }) / Double(radii.count + 1)
        var x = margin + gap
        return radii.enumerated().map { index, radius in
            defer { x += 2 * radius + gap }
            // A small, fixed rise and fall so the row does not look ruled.
            let wave = sin(Double(index) * 2.3) * height * 0.06
            let y = min(max(height * baseline + wave, radius), height - radius * 0.5)
            return Slot(x: x + radius, y: y, radius: radius)
        }
    }
}
