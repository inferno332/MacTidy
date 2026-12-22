// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt

/// Renders the Cotton Studio illustration plates to one PNG for review: `swift run ArtSheet <file.png> [dark]`.
@main
enum ArtSheet {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        let url = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : "art-sheet.png")
        let dark = arguments.contains("dark")
        let renderer = ImageRenderer(
            content: CottonContactSheet()
                .environment(\.colorScheme, dark ? .dark : .light)
        )
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(width: 1120, height: nil)
        var made: CGImage?
        renderer.render { size, draw in
            guard let context = CGContext(
                data: nil,
                width: Int(size.width * 2),
                height: Int(size.height * 2),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.scaleBy(x: 2, y: 2)
            draw(context)
            made = context.makeImage()
        }
        guard let image = made else { print("could not render"); return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
        print(url.path)
    }
}

private struct CottonContactSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            CottonOverviewStage(cpuPercent: 42, memoryPercent: 68, diskPercent: 61)
                .environment(\.cottonReservedLeftWidth, 420)
                .frame(width: 1080, height: 340)
            CottonCenoteStage(usedFraction: 0.64, drillDepth: 1, highlightedStratum: 2)
                .environment(\.cottonReservedLeftWidth, 420)
                .frame(width: 1080, height: 340)
            CottonKnollingStage(parcels: [
                .init(id: "a", title: "Caches", detail: "4.2 GB", weight: 1, selected: 1),
                .init(id: "b", title: "Logs", detail: "310 MB", weight: 0.2),
            ])
                .environment(\.cottonReservedLeftWidth, 420)
                .frame(width: 1080, height: 340)
            CottonSystemStage(isActiveGlow: true)
                .environment(\.cottonReservedLeftWidth, 420)
                .frame(width: 1080, height: 340)
            CottonHistoryStage(isRestoring: true)
                .environment(\.cottonReservedLeftWidth, 420)
                .frame(width: 1080, height: 340)
            CottonMarginStage()
                .environment(\.cottonReservedLeftWidth, 760)
                .frame(width: 1080, height: 340)
        }
        .padding(20)
        .background { CottonPaperFill() }
    }
}
