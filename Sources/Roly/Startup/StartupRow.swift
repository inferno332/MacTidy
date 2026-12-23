// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct StartupRow: View {
    let item: StartupItem
    let isChanging: Bool
    let isNew: Bool
    var runtime: StartupRuntime?
    var indented: Bool = false
    var reserveChevron: Bool = false
    var remove: (() -> Void)?
    let toggle: () -> Void
    @State private var showsDetails = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let warn = Surface.warn(scheme)
        let warnFg = Surface.warnText(scheme)

        HStack(spacing: 12) {
            if reserveChevron && !indented {
                Color.clear.frame(width: 12, height: 1)
            }
            AppIcon(url: item.appURL, fallback: "gearshape.2", size: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Text(item.displayName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                    if isNew {
                        Text("New")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .foregroundStyle(warnFg)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(warn, in: RoundedRectangle(cornerRadius: Radius.badge, style: .continuous))
                    }
                }
                Text(subtitle)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                notes
            }
            .help(item.program)

            Spacer(minLength: 12)

            if isChanging { ProgressView().controlSize(.small) }

            Button("Details", systemImage: "info.circle") { showsDetails = true }
                .labelStyle(.iconOnly)
                .ledgerGhostButton(compact: true)
                .help("What it is and when it starts")
                .popover(isPresented: $showsDetails) { StartupDetails(item: item).paperPopover() }

            if let remove {
                Button("Move to Trash…", action: remove)
                    .ledgerButton()
            }

            if item.canToggle {
                LedgerToggle(
                    label: String(localized: "Run \(item.displayName) at login"),
                    isOn: Binding(get: { item.isEnabled }, set: { _ in toggle() })
                )
            } else {
                Text(item.isEnabled ? "On" : "Off")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(item.isEnabled ? Surface.ok(scheme) : muted)
                    .frame(minWidth: 34, alignment: .trailing)
            }
        }
        .padding(.leading, indented ? 46 : 24)
        .padding(.trailing, 24)
        .padding(.vertical, 10)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Show Details") { showsDetails = true }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.file]) }
            if let program = item.programURL {
                Button("Show Program in Finder") { NSWorkspace.shared.activateFileViewerSelecting([program]) }
            }
            Button("Copy Label") {
                Clipboard.copy(item.label)
            }
        }
    }

    private var subtitle: String {
        [item.vendor, item.appURL == nil ? item.program : item.label].compactMap { $0 }.joined(separator: " · ")
    }
}

extension StartupRow {
    @ViewBuilder fileprivate var notes: some View {
        let warn = Surface.warn(scheme)
        let ok = Surface.ok(scheme)
        let muted = Surface.muted(scheme)

        if item.isProgramMissing {
            note("The program is no longer on this Mac", symbol: "exclamationmark.triangle.fill", color: warn)
        } else if item.isOnDisconnectedDisk {
            note("The program is on a disk that is not connected", symbol: "externaldrive", color: muted)
        } else if let code = runtime?.failureCode {
            note("Stopped with error \(code)", symbol: "exclamationmark.triangle.fill", color: warn)
        } else if runtime?.isRunning == true {
            note("Running", symbol: "circle.fill", color: ok)
        }
        if item.lock == .security {
            note("Security software. Only its vendor or your administrator should turn it off.", symbol: "lock.fill", color: muted)
        }
    }

    private func note(_ text: LocalizedStringKey, symbol: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(color)
        }
        .padding(.top, 2)
    }
}
