// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct MaintenanceView: View {
    @Environment(HistoryStore.self) private var history
    let model: MaintenanceModel

    var body: some View {
        VStack(spacing: 0) {
            Bonsai(lastRun: model.lastRun)
            if let result = model.finds.result {
                RemovalSummary(result: result, dismiss: model.finds.dismissResult).padding([.horizontal, .top], 20)
            }
            List {
                Section {
                    ForEach(MaintenanceTask.allCases.filter { !$0.isRestart }) { task in
                        MaintenanceRow(task: task, outcome: model.outcomes[task], lastRun: model.lastRun[task]) { Task { await model.run(task) } }
                    }
                    RestartRow(model: model)
                } footer: {
                    Text("None of these tasks delete your files or need a password.").font(.callout).foregroundStyle(.secondary)
                }
                Section { DSStoreRow() }
                UpkeepSection()
                MaintenanceFindsSection(model: model.finds)
            }
            if !model.finds.chosen.isEmpty {
                TrashBar(count: model.finds.chosen.count, size: model.finds.chosenSize, isWorking: model.finds.isWorking,
                         question: String(localized: "Move \(model.finds.chosen.count) items to the Trash?")) {
                    await model.finds.trash(using: history)
                }
            }
        }
        .navigationSubtitle("Run only when you have the problem")
    }
}
