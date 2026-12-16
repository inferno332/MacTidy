// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct StartupRow: View {
    let item: StartupItem
    let isChanging: Bool
    let isNew: Bool
    var runtime: StartupRuntime?
    var remove: (() -> Void)?
    let toggle: () -> Void
    @State private var showsDetails = false

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: item.appURL, fallback: "gearshape.2")
            VStack(alignment: .leading) {
                HStack(spacing: 8) {
                    Text(item.displayName).lineLimit(1)
                    if isNew { Text("New").font(.caption.weight(.medium)).foregroundStyle(.tint) }
                }
                Text(subtitle)
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                notes
            }
            .help(item.program)
            Spacer()
            if isChanging { ProgressView().controlSize(.small) }
            Button("Details", systemImage: "info.circle") { showsDetails = true }
                .labelStyle(.iconOnly).buttonStyle(.borderless).help("What it is and when it starts")
                .popover(isPresented: $showsDetails) { StartupDetails(item: item) }
            if item.isProgramMissing, let remove { Button("Move to Trash…", action: remove) }
            if item.canToggle {
                Toggle("Run \(item.displayName) at login", isOn: Binding(get: { item.isEnabled }, set: { _ in toggle() }))
                    .labelsHidden().toggleStyle(.switch).controlSize(.small)
            } else {
                Text(item.isEnabled ? "On" : "Off").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Show Details") { showsDetails = true }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
            if let program = item.programURL {
                Button("Show Program in Finder") { NSWorkspace.shared.activateFileViewerSelecting([program]) }
            }
            Button("Copy Label") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.label, forType: .string)
            }
        }
    }

    private var subtitle: String {
        [item.vendor, item.appURL == nil ? item.program : item.label].compactMap { $0 }.joined(separator: " · ")
    }
}


extension StartupRow {
    @ViewBuilder fileprivate var notes: some View {
        if item.isProgramMissing {
            note("The program is no longer on this Mac", symbol: "exclamationmark.triangle.fill", color: .orange)
        } else if item.isOnDisconnectedDisk {
            note("The program is on a disk that is not connected", symbol: "externaldrive", color: .secondary)
        } else if let code = runtime?.failureCode {
            note("Stopped with error \(code)", symbol: "exclamationmark.triangle.fill", color: .orange)
        } else if runtime?.isRunning == true {
            note("Running", symbol: "circle.fill", color: .green)
        }
        if item.lock == .security {
            note("Security software. Only its vendor or your administrator should turn it off.", symbol: "lock.fill", color: .secondary)
        }
    }

    private func note(_ text: LocalizedStringKey, symbol: String, color: Color) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .font(.callout)
    }
}
