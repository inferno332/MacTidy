// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct CleanRow: View {
    let item: CleanItem
    @Binding var isSelected: Bool
    let protect: () -> Void
    let preview: (URL) -> Void

    var body: some View {
        HStack {
            Toggle(isOn: $isSelected) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(item.title).lineLimit(1)
                        Text((item.location as NSString).abbreviatingWithTildeInPath)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    if item.requests.count > 1 { Text("\(item.requests.count) items").foregroundStyle(.secondary) }
                    Text(bytes(item.size)).monospacedDigit().frame(width: 90, alignment: .trailing)
                }
            }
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
}
