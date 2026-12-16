// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// What started an app, and which of its processes use the most memory.
struct ProcessReason: View {
    let group: ProcessGroup
    let startup: [StartupItem]
    /// Read when the popover opens, never for the list.
    @State private var details: ProcessDetails?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(group.name).font(.headline)
            Text(reason).fixedSize(horizontal: false, vertical: true)
            if let details { ProcessFacts(details: details) }
            if group.count > 1 {
                Divider()
                Grid(alignment: .leading, verticalSpacing: 4) {
                    ForEach(group.members.sorted { $0.memory > $1.memory }.prefix(5)) { process in
                        GridRow {
                            Text(process.name).lineLimit(1).truncationMode(.middle)
                            Text(memoryBytes(process.memory)).monospacedDigit().foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                        }
                    }
                }
                .font(.callout)
            }
            Divider()
            Text(group.appURL?.path ?? group.main.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
        .task {
            let pid = group.main.pid
            details = await Task.detached { ProcessDetails.read(pid: pid) }.value
            // The slower reading follows, so the rest shows at once.
            if let ports = await ListeningPorts.read()[pid] { details?.setPorts(ports) }
        }
    }

    private var reason: String {
        let path = group.main.path
        if let item = startup.first(where: { $0.isEnabled && ($0.program == path || ($0.appURL != nil && $0.appURL == group.appURL)) }) {
            return String(localized: "Starts with your Mac through the startup item “\(item.label)”.")
        }
        if let launcher = group.launcher { return String(localized: "Started by \(launcher).") }
        if ["/System/", "/usr/", "/sbin/", "/bin/"].contains(where: path.hasPrefix), !path.hasPrefix("/usr/local/") {
            return String(localized: "Part of macOS. It starts and stops by itself.")
        }
        return group.appURL == nil
            ? String(localized: "A background program. macOS started it for an app or service.")
            : String(localized: "An app you opened, or one that opens at login.")
    }
}
