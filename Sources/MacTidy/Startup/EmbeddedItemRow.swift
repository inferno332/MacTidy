// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// A background item inside an app. View only: System Settings is the place to turn it off.
struct EmbeddedItemRow: View {
    let item: EmbeddedItem
    /// Nil until launchd has answered.
    let runtime: StartupRuntime?

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: item.app, fallback: "gearshape.2")
            VStack(alignment: .leading) {
                Text(item.appName).lineLimit(1)
                Text(verbatim: "\(kind) · \(item.label)").font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            if let runtime { Text(status(runtime)).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
        .help(item.file.path)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
            Button("Copy Label") { NSPasteboard.general.copy(item.label) }
        }
    }

    private var kind: String {
        switch item.kind {
        case .loginItem: String(localized: "Login item")
        case .agent: String(localized: "Background job")
        case .daemon: String(localized: "System service")
        }
    }

    private func status(_ runtime: StartupRuntime) -> String {
        runtime.isRunning ? String(localized: "Running") : runtime.isLoaded ? String(localized: "On") : String(localized: "Not active")
    }
}
