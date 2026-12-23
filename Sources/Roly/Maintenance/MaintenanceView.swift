// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyArt
import RolyCore

struct MaintenanceView: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme
    let model: MaintenanceModel
    let startup: StartupModel
    @Binding var page: Page
    @AppStorage("systemTableExpanded") private var isTableExpanded = false

    var body: some View {
        let muted = Surface.muted(scheme)
        let isRunningAny = model.outcomes.values.contains(.running)

        SlidingCottonSheet(mode: isTableExpanded ? .expandedTable : .split) {
            VStack(spacing: 0) {
                LedgerPageStrip {
                    SystemSubPicker(page: $page)
                } trailing: {
                    HStack(spacing: 8) {
                        if isTableExpanded {
                            Text(String(localized: "Run only when you have the problem"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(muted)
                        }
                        CottonSheetSlideButton(isTableExpanded: $isTableExpanded)
                    }
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Surface.hairline(scheme)).frame(height: 1)
                }

                if let result = model.finds.result {
                    RemovalSummary(result: result, dismiss: model.finds.dismissResult)
                        .padding(.horizontal, 24)
                        .padding(.top, 14)
                        .transition(.rise)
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
                            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }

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
                    TrashBar(
                        count: model.finds.chosen.count,
                        size: model.finds.chosenSize,
                        isWorking: model.finds.isWorking,
                        question: String(localized: "Move \(model.finds.chosen.count) items to the Trash?")
                    ) {
                        await model.finds.trash(using: history)
                    }
                    .transition(.bottomBar)
                }
            }
            .motion(Motion.settle, value: model.finds.chosen.isEmpty)
            .motion(Motion.settle, value: model.finds.result == nil)
            .besideArtwork(maxWidth: 920)
        } wideStage: {
            SystemScene(startup: startup, page: $page, isBusy: isRunningAny)
        }
    }
}
