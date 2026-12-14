// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct DiskEntryMenu: View {
    let entry: DiskReport.Entry
    let open: () -> Void
    let trash: () -> Void
    let preview: () -> Void

    var body: some View {
        if entry.isDir { Button("Open", action: open) } else { Button("Quick Look", action: preview) }
        Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: entry.path)])
        }
        Divider()
        Button("Move to Trash…", role: .destructive, action: trash)
    }
}
