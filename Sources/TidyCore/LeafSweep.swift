// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Leaves lying on the garden floor that the pointer sweeps aside. A leaf near
/// the pointer is pushed away from it and along the way it moves, then slides
/// to a stop and stays where it was swept, as leaves do under a broom.
///
/// Positions are in points; `step()` advances one frame of a 60 Hz animation.
public struct LeafSweep: Sendable {
    public struct Leaf: Sendable, Equatable {
        public var x: Double, y: Double, angle: Double
        public let size: Double
        /// 0..<1, picks the leaf's color.
        public let tone: Double
        var vx = 0.0, vy = 0.0, spin = 0.0
    }

    /// A round place leaves do not fall on, such as a stone.
    public struct Keepout: Sendable {
        public let x: Double, y: Double, radius: Double
        public init(x: Double, y: Double, radius: Double) { self.x = x; self.y = y; self.radius = radius }
    }

    public private(set) var leaves: [Leaf]
    public let width: Double, height: Double
    /// How much of each frame's speed is kept: the leaves' friction on the sand.
    static let glide = 0.86

    /// `count` leaves scattered the same way every time for the same `seed`.
    public init(count: Int, width: Double, height: Double, keepouts: [Keepout] = [], seed: UInt64 = 11) {
        self.width = width
        self.height = height
        var numbers = Numbers(seed: seed)
        var leaves: [Leaf] = []
        var tries = 0
        while leaves.count < count, tries < count * 20 {
            tries += 1
            let x = numbers.next() * width, y = numbers.next() * height
            let angle = numbers.next() * 2 * .pi, size = 14 + numbers.next() * 10, tone = numbers.next()
            guard !keepouts.contains(where: { hypot(x - $0.x, y - $0.y) < $0.radius }) else { continue }
            leaves.append(Leaf(x: x, y: y, angle: angle, size: size, tone: tone))
        }
        self.leaves = leaves
    }

    /// Pushes the leaves within `radius` of the pointer at (`x`, `y`), which moved by (`dx`, `dy`) since the last call.
    public mutating func sweep(atX x: Double, y: Double, dx: Double, dy: Double, radius: Double) {
        guard radius > 0 else { return }
        for index in leaves.indices {
            let ox = leaves[index].x - x, oy = leaves[index].y - y
            let distance = hypot(ox, oy)
            guard distance < radius else { continue }
            let strength = 1 - distance / radius
            // Away from the pointer, or along its motion when right under it.
            let (ax, ay) = distance > 0.5 ? (ox / distance, oy / distance) : (dx, dy) == (0, 0) ? (1.0, 0.0) : (dx / hypot(dx, dy), dy / hypot(dx, dy))
            let carry = min(hypot(dx, dy), 30) / 30
            leaves[index].vx += (ax * 6 + dx * 0.35) * strength * (0.6 + carry)
            leaves[index].vy += (ay * 6 + dy * 0.35) * strength * (0.6 + carry)
            leaves[index].spin += (index.isMultiple(of: 2) ? 1 : -1) * 0.12 * strength
        }
    }

    /// True while any leaf still slides or turns.
    public var isMoving: Bool {
        leaves.contains { abs($0.vx) + abs($0.vy) > 0.05 || abs($0.spin) > 0.002 }
    }

    /// Moves every leaf one frame and slows it; leaves stop at the edges of the garden.
    public mutating func step() {
        for index in leaves.indices where leaves[index].vx != 0 || leaves[index].vy != 0 || leaves[index].spin != 0 {
            var leaf = leaves[index]
            leaf.x += leaf.vx
            leaf.y += leaf.vy
            leaf.angle += leaf.spin
            if leaf.x < 0 || leaf.x > width { leaf.x = min(max(leaf.x, 0), width); leaf.vx *= -0.3 }
            if leaf.y < 0 || leaf.y > height { leaf.y = min(max(leaf.y, 0), height); leaf.vy *= -0.3 }
            leaf.vx *= Self.glide
            leaf.vy *= Self.glide
            leaf.spin *= Self.glide
            if abs(leaf.vx) + abs(leaf.vy) < 0.05, abs(leaf.spin) < 0.002 { leaf.vx = 0; leaf.vy = 0; leaf.spin = 0 }
            leaves[index] = leaf
        }
    }

    /// Runs the frames until every leaf has stopped, at most `limit` of them.
    public mutating func settle(limit: Int = 240) {
        for _ in 0..<limit where isMoving { step() }
    }
}

/// Repeatable numbers in 0..<1.
private struct Numbers {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}
