// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

/// Controls how far the left cotton paper sheet extends across the window:
/// - `.split`: ~62% clean editorial cotton sheet on the left, ~38% compact torn-paper studio alcove on the right.
/// - `.expandedTable`: ~77% wide cotton sheet for multi-column tables, ~23% narrow right torn margin peek.
enum CottonSheetMode: String, CaseIterable {
    case split
    case expandedTable

    var leftFraction: CGFloat {
        switch self {
        case .split: 0.62
        case .expandedTable: 0.77
        }
    }
}

/// Full-height C0-continuous cotton/charcoal rag window container implementing "The Archivist's Cotton Sheet".
/// The studio plate spans the full `W × H` window canvas (mirror-extending its own pure paper margin to `x = 0`)
/// so there is ZERO color-space seam and ZERO right-edge clipping of Roly at any window size.
struct SlidingCottonSheet<SheetContent: View, WideStage: View>: View {
    let mode: CottonSheetMode
    @ViewBuilder let sheetContent: SheetContent
    @ViewBuilder let wideStage: WideStage

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        mode: CottonSheetMode = .split,
        @ViewBuilder sheetContent: () -> SheetContent,
        @ViewBuilder wideStage: () -> WideStage
    ) {
        self.mode = mode
        self.sheetContent = sheetContent()
        self.wideStage = wideStage()
    }

    var body: some View {
        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)
            // Keep compact right-side alcoves on comfortable widths so text never collides with the torn rim;
            // `.expandedTable` uses the slim vertical margin peek down to 780 pt.
            let hideStage = mode == .split ? W < 980 : W < 780
            let effectiveLeftFrac: CGFloat = hideStage ? 1.0 : mode.leftFraction
            let leftW = floor(W * effectiveLeftFrac)

            ZStack(alignment: .leading) {
                if hideStage {
                    CottonPaperFill()
                        .frame(width: W, height: H)
                } else {
                    Group {
                        if mode == .expandedTable {
                            CottonMarginStage()
                        } else {
                            wideStage
                        }
                    }
                    .environment(\.cottonReservedLeftWidth, leftW)
                    .frame(width: W, height: H)
                }

                sheetContent
                    .frame(width: leftW, height: H, alignment: .topLeading)
            }
            .frame(width: W, height: H)
            .animation(reduceMotion ? nil : Animation.spring(duration: 0.44, bounce: 0.06), value: mode)
        }
    }
}

/// Minimal inline button allowing dense table pages (`Processes`, `Clean Up`, `System`) to glide the cotton
/// sheet smoothly between `.expandedTable` (74% wide table) and `.split` (44% sheet / 56% studio scene).
struct CottonSheetSlideButton: View {
    @Binding var isTableExpanded: Bool

    var body: some View {
        Button {
            withMotion(Motion.settle) {
                isTableExpanded.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isTableExpanded ? "sidebar.trailing" : "arrow.left.and.right")
                    .font(.system(size: 10.5, weight: .semibold))
                Text(isTableExpanded ? "Show Scene" : "Wide Table")
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .ledgerGhostButton(compact: true)
        .help(
            isTableExpanded
                ? String(localized: "Slide the paper sheet left to open Roly’s studio scene")
                : String(localized: "Slide the paper sheet right for a wider multi-column table")
        )
    }
}
