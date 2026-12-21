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
                Departures(model: model)

                // App identity header
                HStack(spacing: 14) {
                    AppIcon(url: app.url, fallback: "app", size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(app.displayName)
                                .font(.system(size: 18, weight: .heavy))
                                .tracking(-0.3)
                                .foregroundStyle(ink)
                                .lineLimit(1)
                            if !app.version.isEmpty {
                                Text(verbatim: "v\(app.version)")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(muted)
                            }
                        }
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
                    Button("Clear selection", systemImage: "xmark") {
                        model.selectedIDs.removeAll()
                    }
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Return to app overview")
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
        let sizedDesc = model.apps.filter { model.size(of: $0) != nil }
            .sorted { (model.size(of: $0) ?? 0) > (model.size(of: $1) ?? 0) }
        let stationIDs = Set(sizedDesc.prefix(5).map(\.id))
        let unused = Array(
            sizedDesc.filter { $0.usage(isRunning: model.isRunning($0)) == .unused }.prefix(6)
        )
        let unusedIDs = Set(unused.map(\.id))
        let otherLarge = Array(
            sizedDesc.filter { !stationIDs.contains($0.id) && !unusedIDs.contains($0.id) }.prefix(8)
        )
        let topBytes = max(sizedDesc.first.flatMap { model.size(of: $0) } ?? 1, 1)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Departures(model: model)

                // Compact editorial intro below the living departure station
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Choose an app")
                            .font(.system(size: 20, weight: .heavy))
                            .tracking(-0.4)
                            .foregroundStyle(ink)
                        Text("Click a suitcase above, a suggestion below, or any row on the left to review its data. Hold ⌘ to select several.")
                            .font(.system(size: 12))
                            .foregroundStyle(muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                // 1. High-value cleanup candidates: apps unused for 6+ months
                if !unused.isEmpty {
                    quickSectionHeader(
                        title: String(localized: "Not used in 6 months"),
                        count: unused.count,
                        ink: ink,
                        muted: muted,
                        rule: rule
                    )
                    ForEach(unused) { app in
                        let appSize = model.size(of: app) ?? 0
                        QuickPickAppRow(
                            app: app,
                            subtitle: quickSubtitle(for: app),
                            isRunning: model.isRunning(app),
                            isUnused: true,
                            size: model.size(of: app),
                            fraction: Double(appSize) / Double(topBytes)
                        ) { commandPressed in
                            selectQuickPick(app.id, commandPressed: commandPressed)
                        }
                    }
                }

                // 2. Other large apps not already standing as suitcases on the station floor
                if !otherLarge.isEmpty {
                    quickSectionHeader(
                        title: String(localized: "More large apps"),
                        count: otherLarge.count,
                        ink: ink,
                        muted: muted,
                        rule: rule
                    )
                    ForEach(otherLarge) { app in
                        let appSize = model.size(of: app) ?? 0
                        QuickPickAppRow(
                            app: app,
                            subtitle: quickSubtitle(for: app),
                            isRunning: model.isRunning(app),
                            isUnused: false,
                            size: model.size(of: app),
                            fraction: Double(appSize) / Double(topBytes)
                        ) { commandPressed in
                            selectQuickPick(app.id, commandPressed: commandPressed)
                        }
                    }
                }
            }
        }
    }

    private func quickSectionHeader(title: String, count: Int, ink: Color, muted: Color, rule: Color) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(ink)
            Spacer()
            Text("\(count)")
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(muted)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
    }

    private func selectQuickPick(_ id: InstalledApp.ID, commandPressed: Bool) {
        if commandPressed {
            if model.selectedIDs.contains(id) { model.selectedIDs.remove(id) }
            else { model.selectedIDs.insert(id) }
        } else {
            model.selectedIDs = [id]
        }
    }

    private func quickSubtitle(for app: InstalledApp) -> String {
        var parts: [String] = []
        if model.isRunning(app) {
            parts.append(String(localized: "Open now"))
        } else {
            switch app.lastSeen {
            case .opened(let date):
                parts.append(String(localized: "Opened \(date.formatted(.relative(presentation: .named)))"))
            case .activity(let date):
                parts.append(String(localized: "Last activity \(date.formatted(.relative(presentation: .named)))"))
            case .unknown:
                parts.append(String(localized: "Last use unknown"))
            }
        }
        if app.isHomebrew { parts.append(String(localized: "Homebrew")) }
        else if app.isAppStore { parts.append(String(localized: "App Store")) }
        else if app.isExternal { parts.append(String(localized: "Other disk")) }
        return parts.joined(separator: " · ")
    }
}

private struct QuickPickAppRow: View {
    let app: InstalledApp
    let subtitle: String
    let isRunning: Bool
    let isUnused: Bool
    let size: Int64?
    let fraction: Double
    let action: (_ commandPressed: Bool) -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        Button {
            action(NSEvent.modifierFlags.contains(.command))
        } label: {
            HStack(spacing: 12) {
                AppIcon(url: app.url, fallback: "app", size: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if isRunning {
                            Rectangle()
                                .fill(Surface.ok(scheme))
                                .frame(width: 5, height: 5)
                        } else if isUnused {
                            Image(systemName: "clock.badge.exclamationmark")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Surface.warn(scheme))
                        }
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(isUnused ? Surface.warn(scheme) : (isRunning ? Surface.ok(scheme) : muted))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 10)
                let barShape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                ZStack(alignment: .leading) {
                    barShape.fill(rule)
                    barShape
                        .fill(isUnused ? Surface.warn(scheme) : Page.apps.accent(scheme))
                        .frame(width: max(4, 84 * CGFloat(max(0, min(1, fraction)))))
                }
                .frame(width: 84, height: 6)

                Text(size.map(bytes) ?? "…")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                    .frame(width: 72, alignment: .trailing)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(isHovered ? ink : muted.opacity(0.65))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(isHovered ? ink.opacity(0.04) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
    }
}
