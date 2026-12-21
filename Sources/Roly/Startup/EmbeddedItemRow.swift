// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// A background item inside an app. View only: System Settings is the place to turn it off.
struct EmbeddedItemRow: View {
    let item: EmbeddedItem
    /// Nil until launchd has answered.
    let runtime: StartupRuntime?
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            AppIcon(url: item.app, fallback: "gearshape.2", size: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.appName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                Text(verbatim: "\(kind) · \(item.label)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 12)
            if let runtime {
                Text(status(runtime))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(runtime.isRunning ? Surface.ok(scheme) : muted)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .help(item.file.path)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
            Button("Copy Label") { Clipboard.copy(item.label) }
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
