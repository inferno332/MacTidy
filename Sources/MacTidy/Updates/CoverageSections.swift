// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Apps that need no update, and apps MacTidy has no way to ask. Both start closed.
struct CoverageSections: View {
    let upToDate: [InstalledApp]
    let withoutSource: [InstalledApp]

    var body: some View {
        if !upToDate.isEmpty {
            Section { DisclosureGroup("Up to date (\(upToDate.count))") { rows(upToDate) } }
        }
        if !withoutSource.isEmpty {
            Section {
                DisclosureGroup("No update source (\(withoutSource.count))") { rows(withoutSource) }
            } footer: {
                Text("These apps do not tell MacTidy where their updates come from. They may update themselves, or you can download a new version from their website.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func rows(_ apps: [InstalledApp]) -> some View {
        ForEach(apps) { app in
            HStack(spacing: 12) {
                AppIcon(url: app.url, fallback: "app.dashed", size: 24)
                Text(app.displayName)
                Spacer()
                Text(app.version).monospacedDigit().foregroundStyle(.secondary)
            }
        }
    }
}
