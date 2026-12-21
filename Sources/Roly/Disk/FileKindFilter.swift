// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// How much each kind of large file takes, a way to see only one kind, and headings by last use.
struct FileKindFilter: View {
    let files: [DiskReport.Entry]
    @Binding var chosen: FileKind?
    @Binding var groupsByAge: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let summary = FileKind.summary(files)
        if !files.isEmpty {
            HStack(spacing: 16) {
                if summary.count > 1 {
                    LedgerMenuButton(title: chosen?.title ?? String(localized: "All kinds")) {
                        Button("All kinds") { chosen = nil }
                        Divider()
                        ForEach(summary, id: \.kind) { item in
                            Button("\(item.kind.title), \(bytes(item.size))") { chosen = item.kind }
                        }
                    }
                }
                HStack(spacing: 8) {
                    LedgerToggle(label: String(localized: "Group by Last Use"), isOn: $groupsByAge)
                    Text("Group by Last Use")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Surface.ink(scheme))
                }
                .help("Put files you have not used for long first")
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
            }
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
