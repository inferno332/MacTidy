// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

/// Lists every app and file that uninstalling the selected apps will move.
struct BatchUninstallView: View {
    @Bindable var model: AppsModel
    @AppStorage("appsSheetExpanded") private var isTableExpanded = true
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        GeometryReader { geo in
            let W = max(1, geo.size.width)
            let showsSideStage = !hidesArtwork && (isTableExpanded ? W >= 760 : W >= 680)
            let artW: CGFloat = isTableExpanded
                ? min(260, max(200, floor(W * 0.24)))
                : min(440, max(300, floor(W * 0.44)))
            let leftW = showsSideStage ? (W - artW) : W

            if showsSideStage {
                ZStack(alignment: .leading) {
                    Group {
                        if isTableExpanded {
                            CottonMarginStage()
                        } else {
                            Departures(model: model)
                        }
                    }
                    .environment(\.cottonReservedLeftWidth, leftW)
                    .frame(width: W, height: geo.size.height)

                    ScrollView {
                        batchChecklist(ink: ink, muted: muted)
                    }
                    .environment(\.cottonStageAvailable, true)
                    .frame(width: leftW, height: geo.size.height)
                    .clipped()
                }
                .animation(Motion.settle, value: isTableExpanded)
            } else {
                ScrollView {
                    batchChecklist(ink: ink, muted: muted)
                }
                .environment(\.cottonStageAvailable, false)
                .frame(width: W, height: geo.size.height)
            }
        }
    }

    private func batchChecklist(ink: Color, muted: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(model.selectedIDs.count) apps selected")
                        .font(.system(size: 20, weight: .heavy))
                        .tracking(-0.4)
                        .foregroundStyle(ink)
                    Spacer()
                    CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                    Button("Clear selection", systemImage: "xmark") {
                        model.selectedIDs.removeAll()
                    }
                    .ledgerGhostButton(compact: true)
                }
                Text("Only data named after each app is included. To choose other data, select one app at a time.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(muted)
                if !model.plan.running.isEmpty {
                    Label("These apps are open and will be asked to quit first: \(model.plan.running.map(\.app.displayName).formatted(.list(type: .and))).",
                          systemImage: "play.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Surface.warn(scheme))
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(model.plan.entries) { entry in
                HStack(spacing: 12) {
                    AppIcon(url: entry.app.url, fallback: "app")
                    Text(entry.app.displayName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    Spacer()
                    Text(model.size(of: entry.app).map(bytes) ?? "…")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(muted)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 11)
                .background(Surface.card(scheme).opacity(0.6))
                .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
                .help(entry.app.url.path)

                ForEach(entry.leftovers) { LeftoverRow(item: $0, selection: $model.chosenLeftovers) }
            }
            SystemFilesList(paths: model.plan.entries.flatMap { model.systemFiles[$0.id] ?? [] })
            if model.isFindingLeftovers {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Looking for related data…")
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
            }
        }
    }
}
