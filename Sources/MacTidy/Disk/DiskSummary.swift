// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct DiskSummary: View {
    let report: DiskReport
    let trail: [URL]
    let open: (Int) -> Void

    private var folder: String {
        report.path == NSHomeDirectory() ? String(localized: "home folder") : (report.path as NSString).abbreviatingWithTildeInPath
    }

    var body: some View {
        PageHero(page: .disk, title: bytes(report.totalSize), message: String(localized: "in \(folder)")) {
            EmptyView()
        } content: {
            if trail.count > 1 {
                HStack(spacing: 4) {
                    ForEach(Array(trail.enumerated()), id: \.offset) { index, folder in
                        if index > 0 { Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary) }
                        Button(folder.lastPathComponent) { open(index) }
                            .buttonStyle(.borderless).lineLimit(1).disabled(index == trail.count - 1)
                    }
                }
            }
            if let status = report.scanStatus, status != .complete {
                ErrorBanner(message: String(localized: "Some items could not be read, so the real total may be higher."))
            }
        }
        .padding([.horizontal, .top], 20)
    }
}
