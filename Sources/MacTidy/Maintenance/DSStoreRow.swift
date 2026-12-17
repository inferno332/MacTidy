// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// A Finder setting, so it is a switch and not a task to run.
struct DSStoreRow: View {
    @State private var isOn = DSStoreSetting().preventsFiles
    @State private var didFail = false

    var body: some View {
        HStack(spacing: 12) {
            RowSymbol(name: "externaldrive", color: .softTeal)
            VStack(alignment: .leading) {
                Text("Stop .DS_Store files on network and USB drives").font(.headline)
                Text("Changes a Finder setting. Takes effect after you log in again.").font(.callout).foregroundStyle(.secondary)
                if didFail { ErrorBanner(message: String(localized: "macOS did not accept the change.")) }
            }
            Spacer()
            Toggle("Stop .DS_Store files on network and USB drives", isOn: Binding(get: { isOn }, set: { change(to: $0) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .padding(.vertical, 8)
    }

    private func change(to wanted: Bool) {
        let setting = DSStoreSetting()
        didFail = !setting.setPreventsFiles(wanted)
        isOn = setting.preventsFiles
    }
}
