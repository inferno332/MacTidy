// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Forgotten developer tools, offered while memory is tight. Nothing is ticked until the user does it.
struct IdleHelpersSection: View {
    let model: ProcessesModel
    @State private var ticked: Set<Int32> = []
    @State private var isAsking = false

    var body: some View {
        if !model.idleHelpers.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Memory is tight. These tools look forgotten, because whatever started them has closed.")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(model.idleHelpers) { helper in
                    HStack {
                        Toggle(isOn: $ticked[contains: helper.id]) {
                            Text(helper.process.name).fontWeight(.medium)
                            Text(helper.kind.text).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(shortMemory(helper.process.memory)).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                Button("Quit Selected…") { isAsking = true }.disabled(chosen.isEmpty)
            }
            .padding(14)
            .confirmationDialog("Quit \(chosen.count) tools?", isPresented: $isAsking) {
                Button("Quit", role: .destructive) { quitChosen() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("They are asked to quit. Anything they have not saved is lost.")
            }
            .onChange(of: model.idleHelpers) { ticked.formIntersection(model.idleHelpers.map(\.id)) }
        }
    }

    private var chosen: [IdleHelper] { model.idleHelpers.filter { ticked.contains($0.id) } }

    private func quitChosen() {
        let helpers = chosen
        ticked = []
        Task { for helper in helpers { await model.stop(helper.process, force: false) } }
    }
}

private extension IdleHelper.Kind {
    var text: String {
        switch self {
        case .gradleDaemon: String(localized: "Gradle build server")
        case .esbuild: String(localized: "esbuild server")
        case .viteServer: String(localized: "Vite dev server")
        case .headlessChrome: String(localized: "Chrome without a window")
        case .typeScriptWatch: String(localized: "TypeScript watcher")
        }
    }
}
