// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics

/// Squarified treemap layout: areas match weights, tiles stay close to square.
public enum Treemap {
    /// `weights` must be in descending order. Non-positive weights get an empty tile.
    public static func layout(_ weights: [Double], in bounds: CGRect) -> [CGRect] {
        var tiles = [CGRect](repeating: .zero, count: weights.count)
        let count = weights.firstIndex { $0 <= 0 } ?? weights.count
        let total = weights[..<count].reduce(0, +)
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return tiles }
        let scale = Double(bounds.width * bounds.height) / total
        let areas = weights[..<count].map { $0 * scale }

        var free = bounds
        var start = 0
        while start < count {
            let side = Double(min(free.width, free.height))
            var end = start + 1
            var sum = areas[start]
            while end < count, worst(areas[start], areas[end], sum + areas[end], side)
                    <= worst(areas[start], areas[end - 1], sum, side) {
                sum += areas[end]
                end += 1
            }
            let depth = side > 0 ? sum / side : 0
            let alongHeight = free.width >= free.height
            var offset = 0.0
            for index in start..<end {
                let length = depth > 0 ? areas[index] / depth : 0
                tiles[index] = alongHeight
                    ? CGRect(x: free.minX, y: free.minY + offset, width: depth, height: length)
                    : CGRect(x: free.minX + offset, y: free.minY, width: length, height: depth)
                offset += length
            }
            if alongHeight {
                free = CGRect(x: free.minX + depth, y: free.minY, width: max(free.width - depth, 0), height: free.height)
            } else {
                free = CGRect(x: free.minX, y: free.minY + depth, width: free.width, height: max(free.height - depth, 0))
            }
            start = end
        }
        return tiles
    }

    private static func worst(_ largest: Double, _ smallest: Double, _ sum: Double, _ side: Double) -> Double {
        let square = side * side, total = sum * sum
        return max(square * largest / total, total / (square * smallest))
    }
}
