// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import SwiftUI
import Testing
@testable import RolyArt

@MainActor
struct CottonStudioTests {
    @Test func everyCottonPlateLoadsAndMatchesCanonicalLeftMarginTone() {
        for plate in CottonPlate.allCases {
            let light = CottonStudioArt.plate(plate, dark: false)
            #expect(light != nil, "Missing light cotton plate for \(plate.rawValue)")
            if let light {
                let rgb = sampleRGB(of: light, x: 4, y: light.height / 2)
                #expect(abs(rgb.r - CottonStudioArt.lightPaperRGB.red) < 0.03)
                #expect(abs(rgb.g - CottonStudioArt.lightPaperRGB.green) < 0.03)
                #expect(abs(rgb.b - CottonStudioArt.lightPaperRGB.blue) < 0.03)
            }

            let dark = CottonStudioArt.plate(plate, dark: true)
            #expect(dark != nil, "Missing dark charcoal plate for \(plate.rawValue)")
            if let dark {
                let rgb = sampleRGB(of: dark, x: 4, y: dark.height / 2)
                #expect(abs(rgb.r - CottonStudioArt.darkPaperRGB.red) < 0.02)
                #expect(abs(rgb.g - CottonStudioArt.darkPaperRGB.green) < 0.02)
                #expect(abs(rgb.b - CottonStudioArt.darkPaperRGB.blue) < 0.02)
            }
        }
        let lightSheet = CottonStudioArt.paperSheet(dark: false)
        let darkSheet = CottonStudioArt.paperSheet(dark: true)
        #expect(lightSheet?.width == 512)
        #expect(darkSheet?.width == 512)
        if let lightSheet {
            let rgb = sampleRGB(of: lightSheet, x: 32, y: 32)
            #expect(abs(rgb.r - CottonStudioArt.lightPaperRGB.red) < 0.015)
            #expect(abs(rgb.g - CottonStudioArt.lightPaperRGB.green) < 0.015)
            #expect(abs(rgb.b - CottonStudioArt.lightPaperRGB.blue) < 0.015)
        }
        if let darkSheet {
            let rgb = sampleRGB(of: darkSheet, x: 32, y: 32)
            #expect(abs(rgb.r - CottonStudioArt.darkPaperRGB.red) < 0.015)
            #expect(abs(rgb.g - CottonStudioArt.darkPaperRGB.green) < 0.015)
            #expect(abs(rgb.b - CottonStudioArt.darkPaperRGB.blue) < 0.015)
        }
        #expect(CottonStudioArt.appIcon() != nil)
    }

    @Test func allCottonGalleryStagesRenderInLightAndDark() {
        let stages: [AnyView] = [
            AnyView(CottonOverviewStage(cpuPercent: 36, memoryPercent: 82, diskPercent: 60)),
            AnyView(CottonCenoteStage(usedFraction: 0.62, focusWeight: 0.75)),
            AnyView(CottonCenoteStage(usedFraction: 0.70, isScanning: true)),
            AnyView(PaperPiece(color: .blue, seed: TornPaper.seed(for: "Library"), isLifted: true, isSelected: true)),
            AnyView(CottonKnollingStage(parcels: [.init(id: "d", title: "DerivedData", detail: "28.4 GB", weight: 1.0, selected: 1)])),
            AnyView(CottonPackingStage(box: .open, items: [.gear: .init(id: "b", title: "Dev folders", detail: "7 GB", selected: 0)], searching: .gear)),
            AnyView(CottonPackingStage(box: .full, boxLabel: .init(id: "s", title: "selected", detail: "7 GB"))),
            AnyView(CottonSystemStage(isActiveGlow: true)),
            AnyView(CottonSystemStage(labels: [.cup: .init(id: "a", title: "Keep Mac Awake", detail: "On", selected: 1)])),
            AnyView(CottonHistoryStage(isRestoring: true)),
            // More moves than there are places on the shelf.
            AnyView(CottonHistoryStage(parcels: (0..<6).map { .init(id: "\($0)", title: "21 Dec", detail: "\($0) MB") })),
            AnyView(CottonMarginStage()),
            AnyView(CottonCornerPeelView(thermalFraction: 0.5)),
        ]

        for scheme in [ColorScheme.light, ColorScheme.dark] {
            for stage in stages {
                let renderer = ImageRenderer(
                    content: stage
                        .frame(width: 480, height: 320)
                        .environment(\.colorScheme, scheme)
                )
                renderer.scale = 1
                renderer.proposedSize = ProposedViewSize(width: 480, height: 320)
                let cg = renderer.cgImage
                #expect(cg != nil)
                #expect(cg?.width == 480)
                #expect(cg?.height == 320)
            }
        }
    }

    @Test func artRectClearsReservedLeftWidthAcrossAllAspectRatios() {
        let sizes: [(CGSize, CGFloat)] = [
            (CGSize(width: 960, height: 700), 614),
            (CGSize(width: 1020, height: 940), 653),
            (CGSize(width: 1240, height: 758), 794),
            (CGSize(width: 1620, height: 900), 1130),
            (CGSize(width: 2400, height: 900), 1910),
        ]

        for plate in [CottonPlate.overview, .system, .history] {
            for dark in [false, true] {
                for (size, leftW) in sizes {
                    let rect = CottonSeamlessBackdrop.artRect(
                        plate: plate, dark: dark, in: size, reservedLeftWidth: leftW
                    )
                    let tearX = rect.minX + rect.width * plate.tearStartFraction
                    #expect(tearX >= leftW - 16, "\(plate.rawValue) collided at \(size): tearX=\(tearX) < \(leftW - 16)")
                    #expect(abs(rect.maxX - size.width) <= 2)
                    #expect(abs(rect.maxY - size.height) <= 2)
                }
            }
        }

        let marginCases: [(CGSize, CGFloat)] = [
            (CGSize(width: 1060, height: 1100), 830),
            (CGSize(width: 1240, height: 758), 974),
            (CGSize(width: 1620, height: 900), 1330),
        ]
        for dark in [false, true] {
            for (size, leftW) in marginCases {
                let rect = CottonSeamlessBackdrop.artRect(
                    plate: .margin, dark: dark, in: size, reservedLeftWidth: leftW
                )
                let tearX = rect.minX + rect.width * CottonPlate.margin.tearStartFraction
                #expect(tearX >= leftW - 2, "margin collided at \(size): tearX=\(tearX) < \(leftW)")
            }
        }

        // Stacked narrow header mode centers island sculptures horizontally.
        let stacked = CGSize(width: 520, height: 210)
        let knollingRect = CottonSeamlessBackdrop.artRect(
            plate: .knolling, dark: true, in: stacked, reservedLeftWidth: 0
        )
        let visualCenterX = knollingRect.minX + knollingRect.width * ((CottonPlate.knolling.tearStartFraction + 1.0) * 0.5)
        #expect(abs(visualCenterX - stacked.width * 0.5) <= 4)
    }

    private func sampleRGB(of image: CGImage, x: Int, y: Int) -> (r: Double, g: Double, b: Double) {
        let patch = 8
        var buf = [UInt8](repeating: 0, count: patch * patch * 4)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(
            data: &buf, width: patch, height: patch,
            bitsPerComponent: 8, bytesPerRow: patch * 4, space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        )!
        ctx.draw(image, in: CGRect(x: -x, y: -(image.height - patch - y), width: image.width, height: image.height))
        var rs = 0.0, gs = 0.0, bs = 0.0
        for i in 0..<(patch * patch) {
            rs += Double(buf[i * 4]) / 255.0
            gs += Double(buf[i * 4 + 1]) / 255.0
            bs += Double(buf[i * 4 + 2]) / 255.0
        }
        let n = Double(patch * patch)
        return (rs / n, gs / n, bs / n)
    }

    @Test func aPieceIsTornTheSameWayEveryTimeAndStaysInItsPlace() {
        let rect = CGRect(x: 10, y: 20, width: 200, height: 120)
        let seed = TornPaper.seed(for: "/Users/me/Library")
        #expect(TornPaper(seed: seed).path(in: rect) == TornPaper(seed: seed).path(in: rect))
        #expect(TornPaper(seed: seed).path(in: rect) != TornPaper(seed: TornPaper.seed(for: "/Users/me/Movies")).path(in: rect))
        #expect(rect.contains(TornPaper(seed: seed).path(in: rect).boundingRect))
        #expect(TornPaper(seed: seed).path(in: .zero).isEmpty)
        #expect(CottonStudioArt.rolyWithSpyglass() != nil)
    }
}
