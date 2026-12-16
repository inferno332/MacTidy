// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct AppRow: View {
    let app: InstalledApp
    let size: Int64?
    let dataSize: Int64?
    let isRunning: Bool
    let clearData: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(url: app.url, fallback: "app")
            VStack(alignment: .leading) {
                Text(app.displayName).lineLimit(1)
                HStack(spacing: 4) {
                    Text(app.version)
                    lastSeen
                    if let source { Text("· \(source)") }
                    if let dataSize, dataSize > 0 { Text("· \(bytes(dataSize)) data") }
                }
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if let size { Text(bytes(size)).monospacedDigit().foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(app.url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([app.url]) }
            Divider()
            Button("Clear Data Only…", action: clearData)
            Divider()
            Button("Copy Name") { Clipboard.copy(app.displayName) }
            Button("Copy Identifier") { Clipboard.copy(app.bundleID) }
        }
    }

    private var source: String? {
        if app.isHomebrew { return String(localized: "Homebrew") }
        if app.isAppStore { return String(localized: "App Store") }
        if app.isExternal { return String(localized: "Other disk") }
        return nil
    }

    @ViewBuilder private var lastSeen: some View {
        if isRunning {
            Text("· open now")
        } else {
            switch app.lastSeen {
            case .opened(let date): old { Text("opened \(date, format: .relative(presentation: .named))") }
            case .activity(let date): old { Text("last activity \(date, format: .relative(presentation: .named))") }
            case .unknown: Text("· last use unknown")
            }
        }
    }

    /// Past six months the text turns orange and gains a symbol, so colour is not the only sign.
    @ViewBuilder private func old(@ViewBuilder _ text: () -> some View) -> some View {
        if app.usage(isRunning: false) == .unused {
            Label { text() } icon: { Image(systemName: "clock.badge.exclamationmark") }
                .foregroundStyle(.orange)
        } else {
            HStack(spacing: 0) { Text("· "); text() }
        }
    }
}
