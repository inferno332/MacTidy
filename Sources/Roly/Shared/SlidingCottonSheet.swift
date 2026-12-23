// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt

enum Artwork {
    /// Leaves the whole window to the content.
    static let hiddenKey = "hidesArtwork"
}

private struct BesideArtwork: ViewModifier {
    let maxWidth: CGFloat
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false

    func body(content: Content) -> some View {
        content.frame(maxWidth: hidesArtwork ? .infinity : maxWidth, alignment: .leading)
    }
}

extension View {
    /// Keeps content clear of the art, and lets it use the whole window when the art is hidden.
    func besideArtwork(maxWidth: CGFloat) -> some View { modifier(BesideArtwork(maxWidth: maxWidth)) }
}

extension EnvironmentValues {
    /// False when the window is too narrow for the right-hand studio stage, so slide toggle buttons hide automatically.
    @Entry var cottonStageAvailable: Bool = true
}

/// Controls how far the left cotton paper sheet extends across the window:
/// - `.split`: responsive editorial cotton sheet on the left, bounded compact torn-paper studio alcove (`320–490 pt`) on the right.
/// - `.expandedTable`: wide multi-column table sheet (`>= 850 pt` before showing the slim `230–290 pt` right torn margin peek).
enum CottonSheetMode: String, CaseIterable {
    case split
    case expandedTable

    /// Computes the left UI sheet width and whether the trailing studio stage is shown for window width `W`.
    func layout(for width: CGFloat) -> (leftWidth: CGFloat, showsStage: Bool) {
        switch self {
        case .split:
            guard width >= 940 else { return (width, false) }
            let artWidth = min(490, max(320, floor(width * 0.36)))
            return (width - artWidth, true)
        case .expandedTable:
            guard width >= 1060 else { return (width, false) }
            let marginWidth = min(290, max(230, floor(width * 0.215)))
            return (width - marginWidth, true)
        }
    }
}

/// Full-height C0-continuous cotton/charcoal rag window container implementing "The Archivist's Cotton Sheet".
/// The studio plate spans the full `W × H` window canvas (mirror-extending its own pure paper margin to `x = 0`)
/// so there is ZERO color-space seam and ZERO right-edge clipping of Roly at any window size.
struct SlidingCottonSheet<SheetContent: View, WideStage: View>: View {
    let mode: CottonSheetMode
    /// The stage stays beside a wide table too, instead of the plain margin.
    let keepsStage: Bool
    @ViewBuilder let sheetContent: SheetContent
    @ViewBuilder let wideStage: WideStage

    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false

    init(
        mode: CottonSheetMode = .split,
        keepsStage: Bool = false,
        @ViewBuilder sheetContent: () -> SheetContent,
        @ViewBuilder wideStage: () -> WideStage
    ) {
        self.mode = mode
        self.keepsStage = keepsStage
        self.sheetContent = sheetContent()
        self.wideStage = wideStage()
    }

    var body: some View {
        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let H = max(1, geo.size.height)
            let metrics = mode.layout(for: W)
            let showsStage = metrics.showsStage && !hidesArtwork
            let leftW = showsStage ? metrics.leftWidth : W

            ZStack(alignment: .leading) {
                if !showsStage {
                    CottonPaperFill()
                        .frame(width: W, height: H)
                } else {
                    Group {
                        if mode == .expandedTable, !keepsStage {
                            CottonMarginStage()
                        } else {
                            wideStage
                        }
                    }
                    .environment(\.cottonReservedLeftWidth, leftW)
                    .frame(width: W, height: H)
                    // VoiceOver reads the page before the scene beside it.
                    .accessibilityElement(children: .contain)
                    .accessibilitySortPriority(-1)
                }

                sheetContent
                    .environment(\.cottonStageAvailable, showsStage)
                    .frame(width: leftW, height: H, alignment: .topLeading)
                    .clipped()
            }
            .frame(width: W, height: H)
            .movement(Motion.settle, value: mode)
        }
    }
}

/// Compact icon-only toggle button allowing dense table pages (`Processes`, `Clean Up`, `System`, etc.)
/// to glide between `.expandedTable` and `.split`, plus registers the ⌘\ View menu command.
/// Hides automatically when the window is too narrow for a stage.
struct CottonSheetSlideButton: View {
    @Binding var isTableExpanded: Bool
    /// The stage holds a map of the list, not a scene.
    var showsMap = false
    @Environment(\.cottonStageAvailable) private var isStageAvailable
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false

    private var commandTitle: String {
        isTableExpanded ? (showsMap ? String(localized: "Show Larger Map") : String(localized: "Show Studio Scene")) : String(localized: "Expand Table")
    }

    var body: some View {
        if isStageAvailable {
            Button(action: toggle) {
                Image(systemName: isTableExpanded ? "sidebar.trailing" : "arrow.left.and.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .frame(width: 14, height: 14)
            }
            .ledgerGhostButton(compact: true)
            .frame(height: 26)
            .accessibilityLabel(commandTitle)
            .help(
                isTableExpanded
                    ? (showsMap ? String(localized: "Show a larger map (⌘\\)") : String(localized: "Show Roly’s studio scene (⌘\\)"))
                    : String(localized: "Use a wider multi-column table (⌘\\)")
            )
            .focusedSceneValue(\.toggleScene, PageCommand(title: commandTitle, isEnabled: true, run: toggle))
        } else if hidesArtwork, !isTableExpanded {
            // Without the art there is room for every column and control.
            Color.clear.frame(width: 0, height: 0).onAppear { isTableExpanded = true }
        }
    }

    private func toggle() {
        withMotion(Motion.settle) {
            isTableExpanded.toggle()
        }
    }
}
