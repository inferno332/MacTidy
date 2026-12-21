// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Apps that need no update, and apps MacTidy has no way to ask. Both start closed.
struct CoverageSections: View {
    let upToDate: [InstalledApp]
    let withoutSource: [InstalledApp]
    @State private var showUpToDate = false
    @State private var showWithoutSource = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        if !upToDate.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Button { showUpToDate.toggle() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(muted)
                            .rotationEffect(.degrees(showUpToDate ? 90 : 0))
                        Text("Up to date (\(upToDate.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ink)
                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                if showUpToDate {
                    rows(upToDate)
                }
            }
        }

        if !withoutSource.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Button { showWithoutSource.toggle() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(muted)
                            .rotationEffect(.degrees(showWithoutSource ? 90 : 0))
                        Text("No update source (\(withoutSource.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ink)
                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                if showWithoutSource {
                    rows(withoutSource)
                }

                Text("These apps do not tell MacTidy where their updates come from. They may update themselves, or you can download a new version from their website.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(muted)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
            }
        }
    }

    private func rows(_ apps: [InstalledApp]) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        return ForEach(apps) { app in
            HStack(spacing: 12) {
                AppIcon(url: app.url, fallback: "app.dashed", size: 22)
                Text(app.displayName)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(ink)
                Spacer()
                Text(app.version)
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(muted)
            }
            .padding(.leading, 42)
            .padding(.trailing, 24)
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }
        }
    }
}
