// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

struct CleanRow: View {
    let item: CleanItem
    @Binding var isSelected: Bool
    /// The open app that uses these files. They cannot be selected until it quits.
    let owner: OpenApp?
    let quit: (OpenApp) -> Void
    let protect: () -> Void
    let preview: (URL) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            LedgerCheckbox(isChecked: $isSelected, label: item.title)
                .disabled(owner != nil)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                Text(place)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            if let owner { CleanBadge(title: "In use by \(owner.name)", symbol: "lock.fill", isWarning: true) }
            if item.isInstalled { CleanBadge(title: "App installed", symbol: "checkmark") }
            if item.isSynced {
                CleanBadge(title: "In iCloud", symbol: "icloud")
                    .help("Removing this file also removes it from your other devices")
            }
            Spacer(minLength: 8)
            if item.requests.count > 1 {
                Text("\(item.requests.count) items")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(muted)
            }
            Text(bytes(item.size))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(ink)
                .frame(width: 86, alignment: .trailing)
            if let owner, owner.canQuit {
                Button("Quit \(owner.name)") { quit(owner) }
                    .ledgerButton()
            }
            if let url = item.previewURL {
                Button("Quick Look", systemImage: "eye") { preview(url) }
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Look at this file (Space)")
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        .background(
            isSelected ? Surface.tintWash(.brand, scheme) : Color.clear,
            in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if owner == nil { isSelected.toggle() }
        }
        .help(item.requests.prefix(12).map(\.path).joined(separator: "\n"))
        .contextMenu {
            if let url = item.previewURL {
                Button("Open") { NSWorkspace.shared.open(url) }
                Button("Quick Look") { preview(url) }
            }
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: item.requests[0].path)])
            }
            Button("Always Skip This Item", action: protect)
        }
    }

    private var place: String {
        let path = (item.location as NSString).abbreviatingWithTildeInPath
        guard let dates = item.sessionDates else { return path }
        let range = (dates.lowerBound..<dates.upperBound).formatted(date: .abbreviated, time: .omitted)
        return "\(range) · \(path)"
    }
}
