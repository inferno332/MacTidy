// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct DiskSummary: View {
    let report: DiskReport
    let trail: [URL]
    let growth: ScanGrowth?
    let open: (Int) -> Void

    private var folder: String {
        if report.path == "/" { return String(localized: "whole disk") }
        return report.path == NSHomeDirectory() ? String(localized: "home folder") : (report.path as NSString).abbreviatingWithTildeInPath
    }

    /// Used space on the startup disk that the scan does not list, such as system areas.
    private var unlisted: Int64 {
        let values = try? URL(filePath: "/").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey])
        let used = Int64((values?.volumeTotalCapacity ?? 0) - (values?.volumeAvailableCapacity ?? 0))
        return DiskShare.unlisted(volumeUsed: used, scanned: report.totalSize)
    }

    /// The whole path, with the middle of a long one in a menu.
    private var breadcrumbs: some View {
        let levels = FolderTrail.levels(count: trail.count)
        return HStack(spacing: 4) {
            crumbs(levels.before)
            if !levels.hidden.isEmpty {
                separator
                Menu {
                    ForEach(levels.hidden, id: \.self) { index in Button(trail[index].lastPathComponent) { open(index) } }
                } label: {
                    Text(verbatim: "…")
                }
                .menuStyle(.borderlessButton).fixedSize()
                .help("Folders in between").accessibilityLabel("Folders in between")
            }
            crumbs(levels.after)
        }
    }

    private func crumbs(_ range: Range<Int>) -> some View {
        ForEach(range, id: \.self) { index in
            if index > 0 { separator }
            if index == trail.count - 1 {
                Text(trail[index].lastPathComponent).foregroundStyle(Surface.ink(scheme)).lineLimit(1)
            } else {
                Button(trail[index].lastPathComponent) { open(index) }
                    .buttonStyle(.plain).foregroundStyle(Surface.muted(scheme)).lineLimit(1)
            }
        }
    }

    private var separator: some View { Image(systemName: "chevron.forward").font(.caption).foregroundStyle(Surface.muted(scheme)) }

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PageHeader(title: bytes(report.totalSize), message: String(localized: "in \(folder)")) {
            EmptyView()
        } content: {
            breadcrumbs
            if let growth { GrowthLine(growth: growth) }
            if report.path == "/", unlisted > 0 {
                Text("About \(bytes(unlisted)) more is in system areas and snapshots that are not listed.")
                    .font(.callout).foregroundStyle(Surface.muted(scheme))
            }
            if let status = report.scanStatus, status != .complete {
                ErrorBanner(message: String(localized: "Some items could not be read, so the real total may be higher."))
                AccessNotice(message: String(localized: "macOS hides some folders from Roly until you allow Full Disk Access."))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
        }
    }
}

/// "Up 2 GB since Monday", and which folders it came from when it was a lot.
private struct GrowthLine: View {
    let growth: ScanGrowth
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let change = growth.totalChange, change != 0 {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(change)).font(.callout).foregroundStyle(Surface.ink(scheme))
                let growers = growth.largestGrowers()
                if !growers.isEmpty {
                    Text("Mostly in \(growers.map { "\(($0.path as NSString).lastPathComponent) (+\(bytes($0.change)))" }.formatted())")
                        .font(.callout).foregroundStyle(Surface.muted(scheme))
                }
            }
        }
    }

    private func title(_ change: Int64) -> String {
        let size = bytes(abs(change))
        guard let date = growth.since?.formatted(.dateTime.weekday().day().month().hour().minute()) else {
            return change > 0 ? String(localized: "Up \(size) since the last scan") : String(localized: "Down \(size) since the last scan")
        }
        return change > 0 ? String(localized: "Up \(size) since \(date)") : String(localized: "Down \(size) since \(date)")
    }
}
