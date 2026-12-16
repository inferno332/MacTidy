// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// How much each kind of large file takes, and a way to see only one kind.
struct FileKindFilter: View {
    let files: [DiskReport.Entry]
    @Binding var chosen: FileKind?

    var body: some View {
        let summary = FileKind.summary(files)
        if summary.count > 1 {
            Picker("Show", selection: $chosen) {
                Text("All kinds").tag(FileKind?.none)
                Divider()
                ForEach(summary, id: \.kind) { Text("\($0.kind.title), \(bytes($0.size))").tag(Optional($0.kind)) }
            }
            .fixedSize()
            .padding(.horizontal, 20)
        }
    }
}

private extension FileKind {
    var title: String {
        switch self {
        case .video: String(localized: "Video")
        case .audio: String(localized: "Audio")
        case .image: String(localized: "Images")
        case .archive: String(localized: "Archives")
        case .diskImage: String(localized: "Disk images")
        case .model: String(localized: "AI models")
        case .document: String(localized: "Documents")
        case .other: String(localized: "Other")
        }
    }
}
