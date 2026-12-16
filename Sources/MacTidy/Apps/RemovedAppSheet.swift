// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// What an app left in the Library after the user removed it. Nothing starts ticked.
struct RemovedAppSheet: View {
    @Bindable var model: RemovedAppsModel
    let removed: RemovedAppsModel.Removed

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("\(removed.app.displayName) left data behind").font(.title3.weight(.semibold))
                    Text("The app is gone. Keep the data if you plan to install it again.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Close") { model.reviewing = nil }.keyboardShortcut(.cancelAction).disabled(model.isMoving)
            }
            .padding(20)
            if let message = model.message { ErrorBanner(message: message).padding([.horizontal, .bottom], 20) }
            if let result = model.result {
                RemovalSummary(result: result) { model.reviewing = nil }.padding([.horizontal, .bottom], 20)
            } else {
                List {
                    LeftoverSection(title: String(localized: "App data"), note: nil,
                                    items: removed.leftovers.filter(\.isCertain), selection: $model.chosen)
                    LeftoverSection(title: String(localized: "Possibly related"),
                                    note: String(localized: "Same name, or shared with another app. Select only if you are sure."),
                                    items: removed.leftovers.filter { !$0.isCertain }, selection: $model.chosen)
                }
                .frame(height: 320)
                let chosen = removed.leftovers.filter { model.chosen.contains($0.id) }
                TrashBar(count: chosen.count, size: chosen.reduce(0) { $0 + $1.size }, isWorking: model.isMoving,
                         question: String(localized: "Remove the data of \(removed.app.displayName)?")) { await model.trash(removed) }
            }
        }
        .frame(width: 620)
        .interactiveDismissDisabled(model.isMoving)
    }
}
