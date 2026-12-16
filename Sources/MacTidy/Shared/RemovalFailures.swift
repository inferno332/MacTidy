// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// What stayed where it was, grouped by the reason.
struct RemovalFailures: View {
    let failures: [RemovalFailure]
    var title: String?

    var body: some View {
        DisclosureGroup(title ?? String(localized: "\(failures.count) items could not be moved")) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(RemovalFailure.Kind.allCases, id: \.self) { kind in
                        let group = failures.filter { $0.kind == kind }
                        if !group.isEmpty {
                            header(kind, count: group.count)
                            ForEach(group, content: FailureRow.init)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)
        }
    }

    private func header(_ kind: RemovalFailure.Kind, count: Int) -> some View {
        HStack {
            Text("\(kind.title) (\(count))").font(.callout.weight(.medium))
            Spacer()
            if kind == .permission {
                Link("Allow Full Disk Access…", destination: URL(
                    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
            }
        }
        .padding(.top, 6)
    }
}

private struct FailureRow: View {
    let failure: RemovalFailure

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(failure.path).font(.caption.monospaced()).lineLimit(1).truncationMode(.middle).help(failure.path)
                Text(failure.reason).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Group {
                if failure.kind != .missing {
                    Button("Show in Finder", systemImage: "folder") {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: failure.path)])
                    }
                    .help("Show in Finder")
                }
                Button("Copy Path", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(failure.path, forType: .string)
                }
                .help("Copy Path")
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
        }
    }
}

extension RemovalFailure.Kind {
    var title: String {
        switch self {
        case .permission: String(localized: "Not allowed by macOS")
        case .inUse: String(localized: "App is open")
        case .changed: String(localized: "Changed since the scan")
        case .protected: String(localized: "Protected")
        case .missing: String(localized: "Already gone")
        case .other: String(localized: "Other problems")
        }
    }
}
