// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Files in /Library that stay behind. They can be looked at, not selected.
struct SystemFilesList: View {
    let paths: [String]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        if !paths.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                LedgerSectionHeader(
                    title: String(localized: "Needs an administrator, not moved"),
                    detail: "\(paths.count)",
                    horizontalPadding: 24
                )
                Text("These files are for every user of this Mac. MacTidy leaves them where they are. You can remove them in Finder.")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                ForEach(paths, id: \.self) { path in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(path)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if let kind = LibraryKind(path: path) {
                                Text(kind.title)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(muted)
                            }
                        }
                        Spacer(minLength: 10)
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)]) }
                            .ledgerGhostButton(compact: true)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
                    .help(path)
                }
            }
        }
    }
}
