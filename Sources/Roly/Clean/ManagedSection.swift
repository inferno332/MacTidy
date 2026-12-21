// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Large data that only its own app should clean up. Nothing here can be selected.
struct ManagedSection: View {
    let items: [ManagedItem]
    let isSearching: Bool
    @State private var isExpanded = false

    var body: some View {
        let isOpen = isExpanded || isSearching
        CleanGroupHeader(title: String(localized: "Managed by other apps"),
                         note: String(localized: "Large data that is safer to clean up where it was made. Shown for information and not counted above."),
                         symbol: "externaldrive.badge.person.crop", color: .softBlue, size: items.reduce(0) { $0 + $1.size },
                         count: String(localized: "\(items.count) items"), isOpen: isOpen) {
            isExpanded.toggle()
        } selector: {} accessory: {
            CleanBadge(title: "Information only", symbol: "info.circle")
        }
        if isOpen {
            ForEach(items) { ManagedRow(item: $0).padding(.leading, 52) }
        }
    }
}

private struct ManagedRow: View {
    let item: ManagedItem
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                Text((item.path as NSString).abbreviatingWithTildeInPath)
                    .font(.caption.monospaced())
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.advice)
                    .font(.caption)
                    .foregroundStyle(muted)
            }
            Spacer()
            Text(bytes(item.size))
                .monospacedDigit()
                .foregroundStyle(ink)
            Button("Show in Finder", systemImage: "folder", action: showInFinder)
                .labelStyle(.iconOnly)
                .ledgerGhostButton(compact: true)
                .help("Show in Finder")
        }
        .help(item.path)
        .contextMenu { Button("Show in Finder", action: showInFinder) }
    }

    private func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: item.path)]) }
}

private extension ManagedItem {
    /// Where to free this space. The names come from Mole.
    var advice: String {
        func has(_ words: String...) -> Bool { words.contains(where: name.localizedCaseInsensitiveContains) }
        return if has("Mail") {
            String(localized: "Delete messages and attachments in Mail.")
        } else if has("iOS backups") {
            String(localized: "Connect the device, then choose Manage Backups in Finder.")
        } else if has("Simulator") {
            String(localized: "Delete simulators in Xcode, under Window > Devices and Simulators.")
        } else if has("Xcode") {
            String(localized: "Manage it in Xcode, in the Organizer or under Settings > Locations.")
        } else if has("Docker", "OrbStack", "Lima") {
            String(localized: "Delete images, volumes and machines you do not need in the app that runs them.")
        } else if has("Android") {
            String(localized: "Manage it in Android Studio, with the Device Manager and the SDK Manager.")
        } else if has("LM Studio", "Hugging Face", "model") {
            String(localized: "Delete models in the app or tool that downloaded them.")
        } else if has("macOS updates") {
            String(localized: "macOS uses these for updates and clears them itself.")
        } else if has("pnpm", "Maven", "Ivy", "NuGet", "Deno", "conda", "Gradle") {
            String(localized: "Use the cleanup command of the package manager.")
        } else {
            String(localized: "Manage it in the app or tool that made it.")
        }
    }
}
