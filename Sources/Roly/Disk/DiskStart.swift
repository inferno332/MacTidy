// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct DiskStart: View {
    let model: DiskModel
    @State private var volumes: [MountedVolume] = []
    @State private var hoveredTargetID: String?
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.hairline(scheme)
        let usedFrac = (live.metrics?.disk?.percent ?? 55) / 100.0

        SlidingCottonSheet(mode: .split) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(kickerText)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(Page.disk.accent(scheme))

                        Text("See what is filling your disk.")
                            .font(.system(size: 34, weight: .heavy))
                            .tracking(-1.0)
                            .lineSpacing(-2)
                            .foregroundStyle(ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)

                        Text("Bigger tiles take more space. macOS may ask for permission to read some folders during the scan.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 8)

                        HStack(spacing: 10) {
                            Button { model.start(at: .homeDirectory) } label: {
                                HStack(spacing: 5) {
                                    Text("Scan Home Folder")
                                    Text(verbatim: "→")
                                }
                            }
                            .startAction()
                            .onHover { inside in
                                if inside { hoveredTargetID = "home" }
                                else if hoveredTargetID == "home" { hoveredTargetID = nil }
                            }

                            Button("Choose Folder…", action: model.chooseFolder)
                                .ledgerButton(compact: false)
                                .keyboardShortcut("o")
                        }
                        .padding(.top, 18)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 26)
                    .padding(.bottom, 22)

                    Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28)

                    liveDiskStrip

                    Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(String(localized: "Quick-scan locations").uppercased())
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(0.7)
                                .foregroundStyle(muted)
                            Spacer()
                            Text("\(quickTargets.count)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(muted)
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, 16)
                        .padding(.bottom, 6)

                        ForEach(Array(quickTargets.enumerated()), id: \.element.id) { rank, target in
                            DiskLocationRow(
                                title: target.title,
                                subtitle: target.subtitle,
                                swatch: CottonCenoteStage.mineralColor(rank: min(rank, 4), dark: scheme == .dark),
                                isHighlighted: hoveredTargetID == target.id,
                                onHoverChange: { inside in
                                    if inside { hoveredTargetID = target.id }
                                    else if hoveredTargetID == target.id { hoveredTargetID = nil }
                                }
                            ) {
                                model.start(at: target.url)
                            }
                        }
                    }
                    .padding(.bottom, 24)
                }
            }
        } wideStage: {
            CottonCenoteStage(
                usedFraction: usedFrac,
                drillDepth: 0,
                strata: startStrata,
                highlightedID: hoveredTargetID,
                onSelectStratum: { id in
                    if let target = quickTargets.first(where: { $0.id == id }) {
                        model.start(at: target.url)
                    } else {
                        model.start(at: .homeDirectory)
                    }
                },
                onHoverStratum: { hoveredTargetID = $0 }
            ) {
                model.start(at: .homeDirectory)
            }
        }
        .task {
            let found = await Task.detached(priority: .utility) { MountedVolume.others() }.value
            if found != volumes { volumes = found }
        }
    }

    private var kickerText: String {
        if let disk = live.metrics?.disk {
            return String(localized: "DISK USAGE · \(bytes(disk.total).uppercased())")
        }
        return String(localized: "DISK USAGE")
    }

    @ViewBuilder private var liveDiskStrip: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let warn = Surface.warn(scheme)
        let ok = Surface.ok(scheme)

        if let disk = live.metrics?.disk {
            let isTight = disk.percent >= 90
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(bytes(disk.used))
                            .font(.system(size: 24, weight: .heavy))
                            .tracking(-0.5)
                            .monospacedDigit()
                            .foregroundStyle(ink)
                        Text("used of \(bytes(disk.total))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(muted)
                    }
                    Spacer()
                    Text("\(bytes(disk.free)) available")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(isTight ? warn : ok)
                }

                GeometryReader { geo in
                    let fraction = max(0, min(1, disk.percent / 100))
                    let barShape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                    ZStack(alignment: .leading) {
                        barShape.fill(rule)
                        barShape
                            .fill(isTight ? warn : Page.disk.accent(scheme))
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: 6)

                HStack(spacing: 10) {
                    Text("\(Int(disk.percent.rounded()))% used")
                    Text(verbatim: "·")
                    Text("Click any folder below to inspect space immediately")
                        .lineLimit(1)
                }
                .font(.system(size: 11, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(muted)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        } else {
            HStack {
                Text("Reading disk capacity…")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(muted)
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
        }
    }

    private struct QuickTarget: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let url: URL
    }

    private var quickTargets: [QuickTarget] {
        var targets: [QuickTarget] = [
            QuickTarget(id: "home", title: String(localized: "Home Folder"), subtitle: NSHomeDirectory(), url: .homeDirectory),
            QuickTarget(id: "root", title: String(localized: "Whole Disk"), subtitle: "/", url: URL(filePath: "/")),
        ]
        for volume in volumes {
            targets.append(QuickTarget(id: "vol-\(volume.url.path)", title: volume.name, subtitle: volume.url.path, url: volume.url))
        }
        let known = Set(targets.map { $0.url.path })
        for path in model.recent.paths where !known.contains(path) {
            let url = URL(filePath: path)
            targets.append(QuickTarget(
                id: "recent-\(path)",
                title: url.lastPathComponent.isEmpty ? path : url.lastPathComponent,
                subtitle: (path as NSString).abbreviatingWithTildeInPath,
                url: url
            ))
        }
        return targets
    }

    private var startStrata: [SceneItem] {
        let disk = live.metrics?.disk
        return Array(quickTargets.prefix(5)).enumerated().map { idx, target in
            let detail: String
            switch target.id {
            case "home":
                detail = "~"
            case "root":
                detail = disk.map { bytes($0.used) } ?? "/"
            default:
                detail = ""
            }
            return SceneItem(
                id: target.id,
                title: target.title,
                detail: detail,
                weight: max(0.25, 1.0 - Double(idx) * 0.18),
                selected: hoveredTargetID == target.id ? 1 : 0
            )
        }
    }
}

private struct DiskLocationRow: View {
    let title: String
    let subtitle: String
    let swatch: Color
    let isHighlighted: Bool
    let onHoverChange: (Bool) -> Void
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.hairline(scheme)
        let strongRule = Surface.strongEdge(scheme)
        let active = isHovered || isHighlighted

        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(swatch)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(ink)
                    Text(subtitle)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 10)
                let btnShape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                Text("Scan →")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(active ? ink.opacity(0.08) : Surface.card(scheme), in: btnShape)
                    .overlay { btnShape.strokeBorder(strongRule.opacity(active ? 0.65 : 0.42), lineWidth: 1) }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .background(active ? ink.opacity(0.04) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1).padding(.horizontal, 28) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            isHovered = inside
            onHoverChange(inside)
        }
    }
}
