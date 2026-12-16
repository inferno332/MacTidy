// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct CleanRow: View {
    let item: CleanItem
    @Binding var isSelected: Bool
    /// The open app that uses these files. They cannot be selected until it quits.
    let owner: OpenApp?
    let quit: (OpenApp) -> Void
    let protect: () -> Void
    let preview: (URL) -> Void

    var body: some View {
        HStack {
            Toggle(isOn: $isSelected) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.title).lineLimit(1)
                        Text(place)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    if let owner { CleanBadge(title: "In use by \(owner.name)", symbol: "lock", color: .orange) }
                    if item.isInstalled { CleanBadge(title: "App installed", symbol: "checkmark", color: .green) }
                    if item.isSynced {
                        CleanBadge(title: "In iCloud", symbol: "icloud", color: .blue)
                            .help("Removing this file also removes it from your other devices")
                    }
                    Spacer()
                    if item.requests.count > 1 { Text("\(item.requests.count) items").foregroundStyle(.secondary) }
                    Text(bytes(item.size)).monospacedDigit().frame(width: 90, alignment: .trailing)
                }
            }
            .disabled(owner != nil)
            if let owner, owner.canQuit { Button("Quit \(owner.name)") { quit(owner) }.controlSize(.small) }
            if let url = item.previewURL {
                Button("Quick Look", systemImage: "eye") { preview(url) }
                    .labelStyle(.iconOnly).buttonStyle(.borderless).help("Look at this file (Space)")
            }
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
