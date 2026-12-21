// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct DiskStart: View {
    let model: DiskModel
    @State private var volumes: [MountedVolume] = []
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let paper = Surface.page(scheme)
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // 1. Full-bleed Living 16-bit Archive Warehouse Diorama (Ottilie + Roly + real disk fullness)
                ZStack(alignment: .topLeading) {
                    WarehouseScene(
                        containers: [],
                        diskPercent: live.metrics?.disk?.percent ?? 0,
                        isScanning: false,
                        reserve: 500,
                        paperOverride: paper
                    )

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            PixelBadgeView(icon: .drawer)
                                .frame(width: 16, height: 14)
                            Text(kickerText)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(muted)
                        }

                        Text("See what is filling your disk")
                            .font(.system(size: 32, weight: .heavy))
                            .tracking(-0.9)
                            .lineSpacing(-2)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)

                        Text("Bigger tiles take more space. macOS may ask for permission to read some folders during the scan.")
                            .font(.system(size: 13))
                            .foregroundStyle(muted)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)

                        Spacer(minLength: 14)

                        HStack(spacing: 6) {
                            Button { model.start(at: .homeDirectory) } label: {
                                HStack(spacing: 5) {
                                    Text("Scan Home Folder")
                                    Text(verbatim: "→")
                                }
                            }
                            .startAction()

                            LedgerMenuButton(title: String(localized: "More Places"), compact: false) {
                                Button("Whole Disk") { model.start(at: URL(filePath: "/")) }
                                ForEach(volumes) { volume in
                                    Button(volume.name) { model.start(at: volume.url) }
                                }
                                if !model.recent.paths.isEmpty {
                                    Divider()
                                    ForEach(model.recent.paths, id: \.self) { path in
                                        Button((path as NSString).abbreviatingWithTildeInPath) { model.start(at: URL(filePath: path)) }
                                    }
                                }
                            }

                            Button("Choose Folder…", action: model.chooseFolder)
                                .ledgerButton(compact: false)
                                .keyboardShortcut("o")
                        }
                    }
                    .frame(width: 444, alignment: .leading)
                    .padding(.leading, 28)
                    .padding(.top, 24)
                    .padding(.bottom, 22)
                }
                .frame(height: 252)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(strongRule).frame(height: 1.5)
                }

                // 2. Full-bleed live disk usage bar
                liveDiskStrip
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(strongRule).frame(height: 1.5)
                    }

                // 3. Full-bleed ruled Quick-Scan Locations list
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("QUICK-SCAN LOCATIONS")
                            .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(ink)
                        Spacer()
                        Text("\(quickTargets.count)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(muted)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 11)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                    ForEach(quickTargets) { target in
                        DiskLocationRow(title: target.title, subtitle: target.subtitle) {
                            model.start(at: target.url)
                        }
                    }
                }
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
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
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
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(isTight ? warn : ok)
                }

                GeometryReader { geo in
                    let fraction = max(0, min(1, disk.percent / 100))
                    ZStack(alignment: .leading) {
                        Rectangle().fill(rule)
                        Rectangle()
                            .fill(isTight ? warn : ink)
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: 10)

                HStack(spacing: 16) {
                    Text("\(Int(disk.percent.rounded()))% used")
                    Text(verbatim: "·")
                    Text("Click any folder below to inspect space immediately")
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
            QuickTarget(
                id: "home",
                title: String(localized: "Home Folder"),
                subtitle: NSHomeDirectory(),
                url: .homeDirectory
            ),
            QuickTarget(
                id: "root",
                title: String(localized: "Whole Disk"),
                subtitle: "/",
                url: URL(filePath: "/")
            ),
        ]
        for volume in volumes {
            targets.append(QuickTarget(
                id: "vol-\(volume.url.path)",
                title: volume.name,
                subtitle: volume.url.path,
                url: volume.url
            ))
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
}

private struct DiskLocationRow: View {
    let title: String
    let subtitle: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)
        let strongRule = Surface.strongEdge(scheme)

        Button(action: action) {
            HStack(spacing: 14) {
                PixelBadgeView(icon: .drawer)
                    .frame(width: 18, height: 16)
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
                Spacer(minLength: 12)
                Text("Scan →")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(isHovered ? ink.opacity(0.08) : Surface.card(scheme))
                    .overlay { Rectangle().strokeBorder(strongRule.opacity(0.65), lineWidth: 1) }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 13)
            .background(isHovered ? ink.opacity(0.04) : Color.clear)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
