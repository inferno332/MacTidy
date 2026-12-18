// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct LeftoversView: View {
    @Bindable var model: AppsModel

    var body: some View {
        if let app = model.selected {
            List {
                Departures(model: model).listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 4, trailing: 14)).listRowSeparator(.hidden)
                HStack(spacing: 12) {
                    AppIcon(url: app.url, fallback: "app", size: 48)
                    VStack(alignment: .leading) {
                        Text(app.displayName).font(.title3.weight(.semibold)).lineLimit(1)
                        Text(app.url.path).font(.callout).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                    }
                    Spacer()
                    Text(model.size(of: app).map(bytes) ?? "…").monospacedDigit()
                }
                .padding(.vertical, 8)
                AppNotes(app: app, blocker: model.blocker, isRunning: model.isSelectedRunning)
                Picker("What to remove", selection: $model.keepsApp) {
                    Text("App and its data").tag(false)
                    Text("Data only").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden()
                if model.isFindingLeftovers {
                    ProgressView("Looking for related data…")
                } else if let skipped = model.skippedSearch {
                    Label(skipped.explanation, systemImage: "info.circle").foregroundStyle(.secondary)
                } else if model.leftovers.isEmpty {
                    Text("No other data found for this app.").foregroundStyle(.secondary)
                }
                LeftoverSection(title: String(localized: "App data"), note: nil,
                                items: model.leftovers.filter(\.isCertain), selection: $model.chosenLeftovers)
                LeftoverSection(title: String(localized: "Possibly related"),
                                note: String(localized: "Same name, or shared with another app. Select only if you are sure."),
                                items: model.leftovers.filter { !$0.isCertain }, selection: $model.chosenLeftovers)
                SystemFilesList(paths: model.systemFiles[app.id] ?? [])
            }
        } else {
            StartPanel(title: String(localized: "Choose an app"),
                       detail: String(localized: "The app and its data appear here so you can review them before uninstalling. Hold ⌘ to choose several apps.")) {
                Departures(model: model).frame(maxWidth: 620)
            } actions: {
                EmptyView()
            } note: {
                EmptyView()
            }
        }
    }
}
