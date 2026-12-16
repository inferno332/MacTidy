// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// How much each kind of large file takes, a way to see only one kind, and headings by last use.
struct FileKindFilter: View {
    let files: [DiskReport.Entry]
    @Binding var chosen: FileKind?
    @Binding var groupsByAge: Bool

    var body: some View {
        let summary = FileKind.summary(files)
        if !files.isEmpty {
            HStack(spacing: 20) {
                if summary.count > 1 {
                    Picker("Show", selection: $chosen) {
                        Text("All kinds").tag(FileKind?.none)
                        Divider()
                        ForEach(summary, id: \.kind) { Text("\($0.kind.title), \(bytes($0.size))").tag(Optional($0.kind)) }
                    }
                    .fixedSize()
                }
                Toggle("Group by Last Use", isOn: $groupsByAge).help("Put files you have not used for long first")
            }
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

extension FileAge {
    var title: String {
        switch self {
        case .week: String(localized: "Used in the last 7 days")
        case .month: String(localized: "Used in the last month")
        case .halfYear: String(localized: "Used in the last 6 months")
        case .year: String(localized: "Used in the last year")
        case .older: String(localized: "Not used for over a year")
        case .unknown: String(localized: "Last use unknown")
        }
    }
}
