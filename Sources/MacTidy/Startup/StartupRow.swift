// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct StartupRow: View {
    let item: StartupItem
    let isChanging: Bool
    let isNew: Bool
    var remove: (() -> Void)?
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: item.appURL, fallback: "gearshape.2")
            VStack(alignment: .leading) {
                HStack(spacing: 8) {
                    Text(item.displayName).lineLimit(1)
                    if isNew { TileBadge(text: String(localized: "New"), isWarning: true) }
                }
                Text(item.appURL == nil ? item.program : item.label)
                    .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                if item.isProgramMissing {
                    Label {
                        Text("The program is no longer on this Mac")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    .font(.callout)
                }
            }
            .help(item.program)
            Spacer()
            if isChanging { ProgressView().controlSize(.small) }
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
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
        }
    }
}
