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
            // The path is what tells two items apart, so the badge gives way first. The Quit button also names the app.
            .layoutPriority(1)
            if let owner {
                ViewThatFits(in: .horizontal) {
                    CleanBadge(title: "In use by \(owner.name)", symbol: "lock.fill", isWarning: true).fixedSize()
                    CleanBadge(title: "In use", symbol: "lock.fill", isWarning: true).fixedSize()
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Surface.warn(scheme))
                        .accessibilityLabel(Text("In use by \(owner.name)"))
                }
                .help("In use by \(owner.name)")
            }
            if item.isInstalled { CleanBadge(title: "App installed", symbol: "checkmark").fixedSize() }
            if item.isSynced {
                CleanBadge(title: "In iCloud", symbol: "icloud")
                    .fixedSize()
                    .help("Removing this file also removes it from your other devices")
            }
            Spacer(minLength: 8)
            if item.requests.count > 1 {
                CleanFilesButton(item: item).fixedSize()
            }
            if let owner, owner.canQuit {
                Button("Quit \(owner.name)") { quit(owner) }
                    .ledgerButton()
                    .fixedSize()
            }
            if let url = item.previewURL {
                Button("Quick Look", systemImage: "eye") { preview(url) }
                    .labelStyle(.iconOnly)
                    .ledgerGhostButton(compact: true)
                    .help("Look at this file (Space)")
            }
            // Last, so the sizes line up whatever buttons a row has.
            Text(bytes(item.size))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(ink)
                .frame(width: 86, alignment: .trailing)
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
        .help(item.location)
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
