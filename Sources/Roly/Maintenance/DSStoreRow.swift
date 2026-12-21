// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// A Finder setting, so it is a switch and not a task to run.
struct DSStoreRow: View {
    @State private var isOn = DSStoreSetting().preventsFiles
    @State private var didFail = false
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        HStack(spacing: 12) {
            RowSymbol(name: "externaldrive", color: .softTeal)
            VStack(alignment: .leading, spacing: 2) {
                Text("Stop .DS_Store files on network and USB drives")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)
                Text("Changes a Finder setting. Takes effect after you log in again.")
                    .font(.system(size: 12))
                    .foregroundStyle(muted)
                if didFail { ErrorBanner(message: String(localized: "macOS did not accept the change.")) }
            }
            Spacer(minLength: 12)
            LedgerToggle(
                label: String(localized: "Stop .DS_Store files on network and USB drives"),
                isOn: Binding(get: { isOn }, set: { change(to: $0) })
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(isHovered ? ink.opacity(0.035) : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private func change(to wanted: Bool) {
        let setting = DSStoreSetting()
        didFail = !setting.setPreventsFiles(wanted)
        isOn = setting.preventsFiles
    }
}
