// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct AppRow: View {
    let app: InstalledApp
    let size: Int64?
    let dataSize: Int64?
    let isRunning: Bool
    let clearData: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let isHeavy = (size ?? 0) >= 500_000_000

        HStack(spacing: 12) {
            AppIcon(url: app.url, fallback: "app")
            VStack(alignment: .leading, spacing: 2) {
                Text(app.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    lastSeen
                    if let source { Text("· \(source)") }
                    if let dataSize, dataSize > 0 { Text("· \(bytes(dataSize)) data") }
                }
                .font(.system(size: 11))
                .foregroundStyle(muted)
                .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let size {
                Text(bytes(size))
                    .font(.system(size: 11.5, weight: isHeavy ? .bold : .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isHeavy ? ink : muted)
            }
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
            HStack(spacing: 5) {
                Rectangle()
                    .fill(Surface.ok(scheme))
                    .frame(width: 5, height: 5)
                Text("Open now")
                    .foregroundStyle(Surface.ok(scheme))
            }
        } else {
            switch app.lastSeen {
            case .opened(let date): old { Text("Opened \(date, format: .relative(presentation: .named))") }
            case .activity(let date): old { Text("Last activity \(date, format: .relative(presentation: .named))") }
            case .unknown: Text("Last use unknown")
            }
        }
    }

    /// Past six months the text turns terracotta and gains a symbol, so colour is not the only sign.
    @ViewBuilder private func old(@ViewBuilder _ text: () -> some View) -> some View {
        if app.usage(isRunning: false) == .unused {
            HStack(spacing: 4) {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.system(size: 10, weight: .semibold))
                text()
            }
            .foregroundStyle(Surface.warn(scheme))
        } else {
            text()
        }
    }
}
