// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Lists every app and file that uninstalling the selected apps will move.
struct BatchUninstallView: View {
    @Bindable var model: AppsModel

    var body: some View {
        List {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(model.selectedIDs.count) apps selected").font(.title3.weight(.semibold))
                Text("Only data named after each app is included. To choose other data, select one app at a time.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            if !model.plan.skipped.isEmpty {
                Section("Will be skipped") {
                    Text("These apps are open. Quit them to include them.").font(.callout).foregroundStyle(.secondary)
                    ForEach(model.plan.skipped) { entry in
                        HStack(spacing: 12) {
                            AppIcon(url: entry.app.url, fallback: "app")
                            Text(entry.app.name).lineLimit(1)
                            Spacer()
                            Button("Quit App") { Task { await model.quit(entry.app) } }
                                .accessibilityLabel("Quit \(entry.app.name)")
                        }
                    }
                }
            }
            ForEach(model.plan.removable) { entry in
                Section {
                    HStack(spacing: 12) {
                        AppIcon(url: entry.app.url, fallback: "app")
                        Text(entry.app.name).font(.headline).lineLimit(1)
                        Spacer()
                        Text(model.sizes[entry.id].map(bytes) ?? "…").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .help(entry.app.url.path)
                    ForEach(entry.leftovers) { LeftoverRow(item: $0, selection: $model.chosenLeftovers) }
                }
            }
            if model.isFindingLeftovers { ProgressView("Looking for related data…") }
        }
    }
}
