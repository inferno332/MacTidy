// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyArt
import RolyCore

/// Says how many files a row covers, and lists every one of them on click.
struct CleanFilesButton: View {
    let item: CleanItem
    @State private var isOpen = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 4) {
                Text("\(item.requests.count) items").font(.system(size: 11, design: .monospaced))
                Image(systemName: "list.bullet").font(.system(size: 10, weight: .semibold))
            }
        }
        .ledgerGhostButton(compact: true)
        .help("See every file in this row")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { CleanFilesList(item: item).paperPopover() }
    }
}

private struct CleanFilesList: View {
    let item: CleanItem
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let files = item.requests.sorted { $0.size > $1.size }
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.headline).foregroundStyle(Surface.ink(scheme))
                Text("Only these \(files.count) items move, \(bytes(item.size)) in total.")
                    .font(.callout).foregroundStyle(Surface.muted(scheme))
            }
            .padding(14)
            Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(files, id: \.path) { file in
                        HStack(spacing: 12) {
                            Text(name(file.path))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(Surface.ink(scheme))
                                .lineLimit(1).truncationMode(.middle)
                                .help(file.path)
                            Spacer(minLength: 8)
                            Text(bytes(file.size))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(Surface.muted(scheme))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .contentShape(.rect)
                        .contextMenu {
                            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: file.path)]) }
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(height: min(CGFloat(files.count) * 26 + 12, 320))
        }
        .frame(width: 460)
        .background { CottonPaperFill() }
    }

    /// The part below the folder the row already names.
    private func name(_ path: String) -> String {
        path.hasPrefix(item.location + "/") ? String(path.dropFirst(item.location.count + 1)) : (path as NSString).abbreviatingWithTildeInPath
    }
}
