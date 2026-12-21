// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct MaintenanceView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    let model: MaintenanceModel

    var body: some View {
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        VStack(spacing: 0) {
            LedgerPageStrip(
                icon: .oilCan,
                title: String(localized: "Maintenance"),
                subtitle: String(localized: "Run only when you have the problem")
            )

            if let result = model.finds.result {
                RemovalSummary(result: result, dismiss: model.finds.dismissResult)
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
            }

            MaintenanceBenchScene(
                runningTaskTitle: model.outcomes.first { $0.value == .running }?.key.title,
                completedCount: model.outcomes.count { $0.value == .done },
                findsCount: model.finds.chosen.count
            )
            .frame(height: 118)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Surface.strongEdge(scheme)).frame(height: 1.5)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    LedgerSectionHeader(
                        title: String(localized: "Quick repairs"),
                        detail: String(localized: "No files deleted"),
                        horizontalPadding: 24
                    )
                    ForEach(MaintenanceTask.allCases.filter { !$0.isRestart }) { task in
                        MaintenanceRow(task: task, outcome: model.outcomes[task], lastRun: model.lastRun[task]) {
                            Task { await model.run(task) }
                        }
                    }
                    RestartRow(model: model)
                    Text("None of these tasks delete your files. Optional Terminal commands may ask for your administrator password.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(muted)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .bottom) { Rectangle().fill(rule).frame(height: 1) }

                    LedgerSectionHeader(
                        title: String(localized: "Finder defaults"),
                        horizontalPadding: 24
                    )
                    .padding(.top, 8)
                    DSStoreRow()

                    UpkeepSection()
                    MaintenanceFindsSection(model: model.finds)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !model.finds.chosen.isEmpty {
                TrashBar(count: model.finds.chosen.count, size: model.finds.chosenSize, isWorking: model.finds.isWorking,
                         question: String(localized: "Move \(model.finds.chosen.count) items to the Trash?")) {
                    await model.finds.trash(using: history)
                }
            }
        }
    }
}
