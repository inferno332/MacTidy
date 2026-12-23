// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// A rectangle torn out by hand. The same seed always tears the same way.
public struct TornPaper: Shape {
    let seed: UInt64
    let depth: CGFloat

    public init(seed: UInt64, depth: CGFloat = 5) {
        self.seed = seed
        self.depth = depth
    }

    /// Stays the same between launches, unlike `Hasher`.
    public static func seed(for text: String) -> UInt64 {
        text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
    }

    public func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        var state = seed | 1
        // A small piece has no room for a deep tear.
        let depth = min(depth, min(rect.width, rect.height) * 0.12)
        func random() -> CGFloat {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return CGFloat(state % 1000) / 1000
        }
        /// How far each point of one side lies inside the rectangle: long waves with fine fibres on them.
        func tear(along length: CGFloat) -> [CGFloat] {
            let count = max(2, Int(length / 4))
            let waves = (0...(count / 6 + 1)).map { _ in random() }
            return (0..<count).map { i in
                let place = CGFloat(i) / 6, wave = Int(place), part = place - CGFloat(wave)
                let smooth = part * part * (3 - 2 * part)
                return depth * (0.75 * (waves[wave] * (1 - smooth) + waves[wave + 1] * smooth) + 0.25 * random())
            }
        }
        var points: [CGPoint] = []
        func side(_ length: CGFloat, _ point: (_ along: CGFloat, _ inward: CGFloat) -> CGPoint) {
            let tears = tear(along: length)
            for (i, inward) in tears.enumerated() { points.append(point(length * CGFloat(i) / CGFloat(tears.count), inward)) }
        }
        side(rect.width) { CGPoint(x: rect.minX + $0, y: rect.minY + $1) }
        side(rect.height) { CGPoint(x: rect.maxX - $1, y: rect.minY + $0) }
        side(rect.width) { CGPoint(x: rect.maxX - $0, y: rect.maxY - $1) }
        side(rect.height) { CGPoint(x: rect.minX + $1, y: rect.maxY - $0) }
        return Path { path in
            path.addLines(points)
            path.closeSubpath()
        }
    }
}

/// One piece of coloured paper with a pale torn edge, lying on the sheet.
public struct PaperPiece: View {
    let color: Color
    let seed: UInt64
    let isLifted: Bool
    let isSelected: Bool
    @Environment(\.colorScheme) private var scheme

    public init(color: Color, seed: UInt64, isLifted: Bool = false, isSelected: Bool = false) {
        self.color = color
        self.seed = seed
        self.isLifted = isLifted
        self.isSelected = isSelected
    }

    public var body: some View {
        let dark = scheme == .dark
        let sheet = CottonStudioArt.paperColor(scheme)
        ZStack {
            TornPaper(seed: seed)
                .fill(isSelected ? Color.primary : Color(.sRGB, white: dark ? 0.62 : 0.99, opacity: 1))
                .shadow(color: .black.opacity(dark ? 0.55 : 0.28), radius: isLifted ? 7 : 2.5, y: isLifted ? 5 : 1.5)
            TornPaper(seed: seed &* 31 &+ 7)
                .fill(sheet)
                .overlay { TornPaper(seed: seed &* 31 &+ 7).fill(color.opacity(dark ? (isLifted ? 0.64 : 0.47) : (isLifted ? 0.84 : 0.68))) }
                .overlay {
                    if let grain = CottonStudioArt.paperSheet(dark: false) {
                        Image(decorative: grain, scale: 1).resizable(resizingMode: .tile)
                            .contrast(2.4)
                            .blendMode(.multiply)
                            .opacity(dark ? 0.55 : 0.6)
                            .clipShape(TornPaper(seed: seed &* 31 &+ 7))
                    }
                }
                .overlay {
                    // The lamp of the studio stands at the top left.
                    TornPaper(seed: seed &* 31 &+ 7)
                        .fill(LinearGradient(colors: [.white.opacity(dark ? 0.10 : 0.22), .black.opacity(dark ? 0.16 : 0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .padding(isSelected ? 3 : 1)
        }
        .compositingGroup()
    }
}
