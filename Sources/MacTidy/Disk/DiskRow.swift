// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct DiskRow: View {
    let entry: DiskReport.Entry
    let total: Int64
    let growth: Int64?
    let open: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.isDir ? "folder.fill" : "doc")
                .foregroundStyle(entry.isDir ? Color.accentColor : .secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(entry.name).lineLimit(1).truncationMode(.middle)
            Spacer()
            if let growth {
                Text("\(growth > 0 ? "+" : "−")\(bytes(abs(growth)))")
                    .font(.callout).monospacedDigit()
                    .foregroundStyle(.secondary)
                    .help("Change since the last scan")
            }
            ProgressView(value: total > 0 ? min(Double(entry.size) / Double(total), 1) : 0)
                .frame(width: 120).accessibilityHidden(true)
            Text(entry.sizeText).monospacedDigit().frame(width: 100, alignment: .trailing)
            Button(action: open) {
                Label("Open", systemImage: "chevron.right").frame(width: 28, height: 24).contentShape(.rect)
            }
                .labelStyle(.iconOnly).buttonStyle(.borderless).help("Open this folder")
                .opacity(entry.isDir ? 1 : 0).disabled(!entry.isDir)
        }
        .padding(.vertical, 4)
    }
}
