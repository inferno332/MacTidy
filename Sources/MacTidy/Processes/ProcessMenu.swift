// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// The actions for one app or process, the same wherever it is listed.
struct ProcessMenu: View {
    struct Pin {
        let isPinned: Bool
        let toggle: () -> Void
    }

    let group: ProcessGroup
    /// Nil where pinning makes no sense, as for a single process.
    var pin: Pin?
    let showReason: () -> Void
    /// True means force.
    let stop: (Bool) -> Void

    var body: some View {
        if let pin {
            Button(pin.isPinned ? "Unpin" : "Pin", systemImage: pin.isPinned ? "pin.slash" : "pin", action: pin.toggle)
        }
        Button("Why Is This Running?", systemImage: "questionmark.circle", action: showReason)
        Button("Show in Finder", systemImage: "folder") {
            NSWorkspace.shared.activateFileViewerSelecting([group.appURL ?? URL(filePath: group.main.path)])
        }
        .disabled(!group.main.path.hasPrefix("/"))
        Button("Copy Name", systemImage: "doc.on.doc") { copy(group.name) }
        Button("Copy PID", systemImage: "number") { copy("\(group.main.pid)") }
        Divider()
        Button("Quit…", systemImage: "rectangle.portrait.and.arrow.right") { stop(false) }.disabled(!group.main.canStop)
        Button("Force Quit…", systemImage: "xmark.octagon") { stop(true) }.disabled(!group.main.canStop)
        if let refusal = group.main.stopRefusal { Text(refusal.text) }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
