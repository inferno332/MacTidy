// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct DiskEntryMenu: View {
    let entry: DiskReport.Entry
    let isSelected: Bool
    let open: () -> Void
    let trash: () -> Void
    let preview: () -> Void
    let toggle: () -> Void

    var body: some View {
        // Asked when the menu opens, so the answer is current.
        let refusal = TrashRefusal.reason(for: entry.path)
        if entry.isDir { Button("Open", action: open) } else { Button("Quick Look", action: preview) }
        Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: entry.path)])
        }
        Divider()
        Button(isSelected ? "Remove from Selection" : "Add to Selection", action: toggle).disabled(refusal != nil)
        Button("Move to Trash…", role: .destructive, action: trash).disabled(refusal != nil)
        if let reason = refusal?.errorDescription { Text(reason) }
        if let owner = ToolData.at(entry.path) {
            Button("Copy “\(owner.command)”") { Clipboard.copy(owner.command) }
        } else if entry.path == URL.cachesDirectory.path {
            Button("Open in Clean Up") { PageRequest.shared.show(.clean) }
        }
    }
}
