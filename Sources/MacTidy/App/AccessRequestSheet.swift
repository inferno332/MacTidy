// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Asks for Full Disk Access at launch while macOS says no. Apps cannot turn it
/// on themselves, so this opens the right place in System Settings and closes
/// by itself once the switch is on.
struct AccessRequestSheet: View {
    @Environment(AccessModel.self) private var access
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AccessModel.declinedKey) private var declined = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                RowSymbol(name: "lock.open", color: .softGreen)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Allow Full Disk Access").font(.headline)
                    Text("Without it, macOS asks again for each app whose files MacTidy looks at, and hides some caches and folders.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("1. Click Open System Settings.")
                Text("2. Turn on MacTidy. If it is not in the list, click + and choose it, or drag it there from Finder.")
            }
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Don’t Ask Again") {
                    declined = true
                    dismiss()
                }
                Spacer()
                Button("Show MacTidy in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }
                Button("Later") { dismiss() }
                Button("Open System Settings") { NSWorkspace.shared.open(FullDiskAccess.settingsURL) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560)
        // A cheap check: opens one file and closes it. Stops when the sheet closes.
        .task {
            while !Task.isCancelled, access.status != .granted {
                try? await Task.sleep(for: .seconds(1))
                access.refresh()
            }
        }
        .onChange(of: access.status) { _, status in
            if status == .granted { dismiss() }
        }
    }
}
