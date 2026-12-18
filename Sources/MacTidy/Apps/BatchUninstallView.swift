// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Lists every app and file that uninstalling the selected apps will move.
struct BatchUninstallView: View {
    @Bindable var model: AppsModel

    var body: some View {
        List {
            Departures(model: model).listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 4, trailing: 14)).listRowSeparator(.hidden)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(model.selectedIDs.count) apps selected").font(.title3.weight(.semibold))
                Text("Only data named after each app is included. To choose other data, select one app at a time.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
            if !model.plan.running.isEmpty {
                Label("These apps are open and will be asked to quit first: \(model.plan.running.map(\.app.displayName).formatted(.list(type: .and))).",
                      systemImage: "play.circle.fill")
            }
            ForEach(model.plan.entries) { entry in
                Section {
                    HStack(spacing: 12) {
                        AppIcon(url: entry.app.url, fallback: "app")
                        Text(entry.app.displayName).font(.headline).lineLimit(1)
                        Spacer()
                        Text(model.size(of: entry.app).map(bytes) ?? "…").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .help(entry.app.url.path)
                    ForEach(entry.leftovers) { LeftoverRow(item: $0, selection: $model.chosenLeftovers) }
                }
            }
            SystemFilesList(paths: model.plan.entries.flatMap { model.systemFiles[$0.id] ?? [] })
            if model.isFindingLeftovers { ProgressView("Looking for related data…") }
        }
    }
}
