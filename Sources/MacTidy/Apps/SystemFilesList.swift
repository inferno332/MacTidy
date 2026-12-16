// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Files in /Library that stay behind. They can be looked at, not selected.
struct SystemFilesList: View {
    let paths: [String]

    var body: some View {
        if !paths.isEmpty {
            Section("Needs an administrator, not moved") {
                Text("These files are for every user of this Mac. MacTidy leaves them where they are. You can remove them in Finder.")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(paths, id: \.self) { path in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(path).lineLimit(1).truncationMode(.middle)
                            if let kind = LibraryKind(path: path) {
                                Text(kind.title).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)]) }
                    }
                    .help(path)
                }
            }
        }
    }
}
