// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct LeftoversView: View {
    @Bindable var model: AppsModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let app = model.selected {
            selectedDetail(app)
        } else {
            emptyDetail
        }
    }

    private func selectedDetail(_ app: InstalledApp) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // App identity header
                HStack(spacing: 14) {
                    AppIcon(url: app.url, fallback: "app", size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.displayName)
                            .font(.system(size: 18, weight: .heavy))
                            .tracking(-0.3)
                            .foregroundStyle(ink)
                            .lineLimit(1)
                        Text(app.url.path)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(muted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    Spacer(minLength: 10)
                    Text(model.size(of: app).map(bytes) ?? "…")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(ink)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                // Mode selector + contextual app notes
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("What to remove")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(muted)
                        Spacer()
                        LedgerSegmentedControl(
                            selection: $model.keepsApp,
                            options: [
                                (false, String(localized: "App and its data")),
                                (true, String(localized: "Data only")),
                            ]
                        )
                    }

                    AppNotes(app: app, blocker: model.blocker, isRunning: model.isSelectedRunning)
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) { Rectangle().fill(strongRule).frame(height: 1.5) }

                if model.isFindingLeftovers {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Looking for related data…")
                            .font(.system(size: 12.5))
                            .foregroundStyle(muted)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                } else if let skipped = model.skippedSearch {
                    Label(skipped.explanation, systemImage: "info.circle")
                        .font(.system(size: 12.5))
                        .foregroundStyle(muted)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                } else if model.leftovers.isEmpty {
                    Text("No other data found for this app.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(muted)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                }

                LeftoverSection(
                    title: String(localized: "App data"),
                    note: nil,
                    items: model.leftovers.filter(\.isCertain),
                    selection: $model.chosenLeftovers
                )
                LeftoverSection(
                    title: String(localized: "Possibly related"),
                    note: String(localized: "Same name, or shared with another app. Select only if you are sure."),
                    items: model.leftovers.filter { !$0.isCertain },
                    selection: $model.chosenLeftovers
                )
                SystemFilesList(paths: model.systemFiles[app.id] ?? [])
            }
        }
    }

    private var emptyDetail: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let largest = largestApps
        let topBytes = max(largest.first.flatMap { model.size(of: $0) } ?? 1, 1)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Full-bleed editorial top header strip
                HStack(alignment: .center, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            PixelBadgeView(icon: .box)
                                .frame(width: 15, height: 15)
                            Text("UNINSTALL APPS")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(muted)
                        }
                        Text("Choose an app")
                            .font(.system(size: 26, weight: .heavy))
                            .tracking(-0.6)
                            .foregroundStyle(ink)
                        Text("The app and its data appear here so you can review them before uninstalling. Hold ⌘ to choose several apps.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    RolyView(.idle, animates: false)
                        .frame(width: 100, height: 76)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                // Full-bleed Largest Apps quick-pick list
                if !largest.isEmpty {
                    HStack {
                        Text("LARGEST APPS")
                            .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(ink)
                        Spacer()
                        Text("\(largest.count)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(muted)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                    ForEach(largest) { app in
                        let appSize = model.size(of: app) ?? 0
                        LargestAppQuickRow(
                            app: app,
                            size: model.size(of: app),
                            fraction: Double(appSize) / Double(topBytes)
                        ) {
                            model.selectedIDs = [app.id]
                        }
                    }
                }
            }
        }
    }

    private var largestApps: [InstalledApp] {
        let sized = model.apps.filter { model.size(of: $0) != nil }
        let source = sized.isEmpty ? model.apps : sized
        return Array(source.sorted { (model.size(of: $0) ?? 0) > (model.size(of: $1) ?? 0) }.prefix(8))
    }
}

private struct LargestAppQuickRow: View {
    let app: InstalledApp
    let size: Int64?
    let fraction: Double
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        Button(action: action) {
            HStack(spacing: 12) {
                AppIcon(url: app.url, fallback: "app", size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    Text((app.url.path as NSString).abbreviatingWithTildeInPath)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 10)
                ZStack(alignment: .leading) {
                    Rectangle().fill(rule)
                    Rectangle()
                        .fill(ink)
                        .frame(width: max(3, 84 * CGFloat(max(0, min(1, fraction)))))
                }
                .frame(width: 84, height: 6)

                Text(size.map(bytes) ?? "…")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                    .frame(width: 72, alignment: .trailing)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(isHovered ? ink.opacity(0.04) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
