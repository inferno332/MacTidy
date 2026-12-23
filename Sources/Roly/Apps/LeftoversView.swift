// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct LeftoversView: View {
    @Bindable var model: AppsModel
    @AppStorage("appsSheetExpanded") private var isTableExpanded = false
    @AppStorage(Artwork.hiddenKey) private var hidesArtwork = false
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

        return GeometryReader { geo in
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
                            CottonKnollingStage(
                                parcels: selectedParcelItems,
                                box: packedLabel == nil ? .open : .full,
                                boxLabel: packedLabel,
                                isPacking: model.isMoving
                            ) { path in
                                if !model.isMoving { toggleLeftoverParcel(path) }
                            }
                        }
                    }
                    .environment(\.cottonReservedLeftWidth, leftW)
                    .frame(width: W, height: geo.size.height)

                    selectedChecklistColumn(app: app, ink: ink, muted: muted)
                        .environment(\.cottonStageAvailable, true)
                        .frame(width: leftW, height: geo.size.height)
                        .clipped()
                }
                .movement(Motion.settle, value: isTableExpanded)
            } else {
                selectedChecklistColumn(app: app, ink: ink, muted: muted)
                    .environment(\.cottonStageAvailable, false)
                    .frame(width: W, height: geo.size.height)
            }
        }
    }

    private func selectedChecklistColumn(app: InstalledApp, ink: Color, muted: Color) -> some View {
        ScrollView {
            selectedChecklistBody(app: app, ink: ink, muted: muted)
        }
    }

    private func selectedChecklistBody(app: InstalledApp, ink: Color, muted: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                AppIcon(url: app.url, fallback: "app", size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(app.displayName)
                            .font(.system(size: 20, weight: .heavy))
                            .tracking(-0.4)
                            .foregroundStyle(ink)
                            .lineLimit(1)
                        if !app.version.isEmpty {
                            Text(verbatim: "v\(app.version)")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(muted)
                        }
                    }
                    Text(app.url.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 8)
                Text(model.size(of: app).map(bytes) ?? "…")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)
                CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                Button("Clear selection", systemImage: "xmark") {
                    model.selectedIDs.removeAll()
                }
                .labelStyle(.iconOnly)
                .ledgerGhostButton(compact: true)
                .help("Return to app overview")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1) }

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

    private var packedLabel: SceneItem? {
        model.removalCount > 0 ? SceneItem.packed(size: model.selectedSize) : nil
    }

    private var selectedParcelItems: [SceneItem] {
        let sorted = model.leftovers.sorted { $0.size > $1.size }.prefix(4)
        let largest = max(sorted.first?.size ?? 1, 1)
        return sorted.map { item in
            SceneItem(
                id: item.id,
                title: item.kind?.title ?? (item.path as NSString).lastPathComponent,
                detail: bytes(item.size),
                weight: Double(item.size) / Double(largest),
                selected: model.chosenLeftovers.contains(item.id) ? 1 : 0
            )
        }
    }

    private func toggleLeftoverParcel(_ id: String) {
        if model.chosenLeftovers.contains(id) {
            model.chosenLeftovers.remove(id)
        } else {
            model.chosenLeftovers.insert(id)
        }
    }

    /// Tied after an uninstall, and while there is nothing to pack yet.
    private var emptyBox: PackingBox { movedLabel != nil || model.apps.isEmpty ? .closed : .open }

    private var movedLabel: SceneItem? {
        model.result.flatMap { $0.moved.isEmpty ? nil : .moved(size: $0.movedSize) }
    }

    private var emptyDetail: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.hairline(scheme)
        let sizedDesc = model.apps.filter { model.orderSize(of: $0) != nil }
            .sorted { (model.orderSize(of: $0) ?? 0) > (model.orderSize(of: $1) ?? 0) }
        let allUnused = sizedDesc.filter { $0.usage(isRunning: model.isRunning($0)) == .unused }
        let unused = Array(allUnused.prefix(6))
        let topBytes = max(sizedDesc.first.flatMap { model.size(of: $0) } ?? 1, 1)
        let candidatePins = Array((unused.isEmpty ? sizedDesc : unused).prefix(4)).map { app -> SceneItem in
            let sz = model.size(of: app) ?? 0
            return SceneItem(
                id: app.id,
                title: app.displayName,
                detail: sz > 0 ? bytes(sz) : "",
                weight: Double(sz) / Double(topBytes),
                selected: model.selectedIDs.contains(app.id) ? 1 : 0
            )
        }

        return GeometryReader { geo in
            let W = max(1, geo.size.width)
            let sideBySide = !hidesArtwork && W >= 680
            let artW = min(460, max(300, floor(W * 0.45)))
            let leftW = W - artW

            if sideBySide {
                ZStack(alignment: .leading) {
                    CottonKnollingStage(parcels: candidatePins, box: emptyBox, boxLabel: movedLabel) { id in
                        selectQuickPick(id, commandPressed: NSEvent.modifierFlags.contains(.command))
                    }
                    .environment(\.cottonReservedLeftWidth, leftW)
                    .frame(width: W, height: geo.size.height)

                    emptyChecklistColumn(ink: ink, muted: muted, rule: rule, unused: unused, unusedCount: allUnused.count, topBytes: topBytes)
                        .frame(width: leftW, height: geo.size.height)
                        .clipped()
                }
            } else if hidesArtwork {
                emptyChecklistColumn(ink: ink, muted: muted, rule: rule, unused: unused, unusedCount: allUnused.count, topBytes: topBytes)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // There is room for two labels at this height.
                        CottonKnollingStage(parcels: Array(candidatePins.prefix(2)), box: emptyBox, boxLabel: movedLabel) { id in
                            selectQuickPick(id, commandPressed: NSEvent.modifierFlags.contains(.command))
                        }
                        .frame(height: 210)
                        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                        emptyChecklistBody(ink: ink, muted: muted, rule: rule, unused: unused, unusedCount: allUnused.count, topBytes: topBytes)
                    }
                }
            }
        }
    }

    private func emptyChecklistColumn(ink: Color, muted: Color, rule: Color, unused: [InstalledApp], unusedCount: Int, topBytes: Int64) -> some View {
        ScrollView {
            emptyChecklistBody(ink: ink, muted: muted, rule: rule, unused: unused, unusedCount: unusedCount, topBytes: topBytes)
        }
    }

    private func emptyChecklistBody(ink: Color, muted: Color, rule: Color, unused: [InstalledApp], unusedCount: Int, topBytes: Int64) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Choose an app")
                    .font(.system(size: 26, weight: .heavy))
                    .tracking(-0.7)
                    .foregroundStyle(ink)
                Text(hidesArtwork
                     ? "Pick an app on the left or a suggestion below. Hold ⌘ to select several."
                     : "Pick an app on the left, a suggestion below, or click a parcel to inspect its data. Hold ⌘ to select several.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 24) }

            if !unused.isEmpty {
                HStack {
                    Text(String(localized: "Not used in 6 months").uppercased())
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(0.7)
                        .foregroundStyle(muted)
                    Spacer()
                    // The list below shows only the largest.
                    Text(verbatim: unusedCount > unused.count ? "\(unused.count)/\(unusedCount)" : "\(unusedCount)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(muted)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 6)

                VStack(spacing: 0) {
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
                .padding(.bottom, 18)
            }
        }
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
                parts.append(String(localized: "Opened \(date.relativeInSentence())"))
            case .activity(let date):
                parts.append(String(localized: "Last activity \(date.relativeInSentence())"))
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
        let rule = Surface.hairline(scheme)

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
                            Circle()
                                .fill(Surface.ok(scheme))
                                .frame(width: 6, height: 6)
                        } else if isUnused {
                            Image(systemName: "clock.badge.exclamationmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Surface.warn(scheme))
                        }
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(isUnused ? Surface.warn(scheme) : (isRunning ? Surface.ok(scheme) : muted))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 8)
                Text(size.map(bytes) ?? "…")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(ink)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isHovered ? ink : muted.opacity(0.65))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 11)
            .background(isHovered ? ink.opacity(0.035) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 24) }
            .contentShape(Rectangle())
        }
        .buttonStyle(FocusablePlainButtonStyle())
        .onHover { isHovered = $0 }
    }
}
