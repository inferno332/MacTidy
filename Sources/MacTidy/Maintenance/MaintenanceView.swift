// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct MaintenanceView: View {
    let model: MaintenanceModel

    var body: some View {
        List {
            Section {
                ForEach(MaintenanceTask.allCases) { task in
                    MaintenanceRow(task: task, outcome: model.outcomes[task]) { Task { await model.run(task) } }
                }
            } footer: {
                Text("None of these tasks delete your files or need a password.").font(.callout).foregroundStyle(.secondary)
            }
        }
        .navigationSubtitle("Run only when you have the problem")
    }
}
