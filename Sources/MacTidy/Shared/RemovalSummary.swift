// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Says what was moved, and lists everything that was not.
struct RemovalSummary: View {
    let result: RemovalResult
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Moved \(result.moved.count) items (\(bytes(result.movedSize))) to the Trash",
                      systemImage: result.moved.isEmpty ? "xmark.circle" : "checkmark.circle.fill")
                Spacer()
                Button("Open Trash", action: openTrash)
                Button("Hide", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly).buttonStyle(.borderless).help("Hide this message")
            }
            if !result.moved.isEmpty {
                Text("Disk space is freed only after you empty the Trash. To get items back, open History.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !result.failures.isEmpty {
                DisclosureGroup("\(result.failures.count) items could not be moved") {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(result.failures) { failure in
                                VStack(alignment: .leading) {
                                    Text(failure.path).font(.caption.monospaced()).lineLimit(1).truncationMode(.middle)
                                    Text(failure.reason).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 140)
                }
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }

    private func openTrash() {
        NSWorkspace.shared.open(URL.homeDirectory.appending(path: ".Trash"))
    }
}
