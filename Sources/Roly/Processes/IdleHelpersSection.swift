// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Forgotten developer tools, offered while memory is tight. Nothing is ticked until the user does it.
struct IdleHelpersSection: View {
    let model: ProcessesModel
    /// Compact 1-line summary mode used on Overview so low-RAM helpers never drown out Heaviest Apps.
    var compact: Bool = false
    var openAll: (() -> Void)? = nil
    @State private var ticked: Set<Int32> = []
    @State private var isAsking = false
    @State private var isExpanded = false
    @Environment(\.colorScheme) private var scheme

    private var totalMemory: Int64 {
        model.idleHelpers.reduce(0) { $0 + $1.process.memory }
    }

    /// Only apply red alert chrome when forgotten helpers hold meaningful memory (>= 200 MB).
    private var isHeavy: Bool { totalMemory >= 200_000_000 }

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)
        let rule = Surface.edge(scheme)

        if !model.idleHelpers.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                if compact && !isExpanded {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(isHeavy ? Surface.warn(scheme) : muted)
                            .frame(width: 6, height: 6)
                        Text(compactSummary)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(ink)
                            .lineLimit(1)
                        Text(shortMemory(totalMemory))
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(muted)
                        Spacer(minLength: 8)
                        Button("Inspect") {
                            withMotion(Motion.settle) { isExpanded = true }
                        }
                        .ledgerGhostButton(compact: true)
                        if let openAll {
                            Button("Review →", action: openAll)
                                .ledgerButton()
                        }
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        Text("Memory is tight. These tools look forgotten, because whatever started them has closed.")
                            .font(.system(size: 12))
                            .foregroundStyle(muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if compact {
                            Button("Collapse") {
                                withMotion(Motion.settle) { isExpanded = false }
                            }
                            .ledgerGhostButton(compact: true)
                        }
                        Button("Quit Selected…") { isAsking = true }
                            .ledgerButton()
                            .disabled(chosen.isEmpty)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(model.idleHelpers.enumerated()), id: \.element.id) { idx, helper in
                            HStack(spacing: 10) {
                                LedgerCheckbox(isChecked: $ticked[contains: helper.id], label: helper.process.name)
                                Text(helper.process.name)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(ink)
                                    .lineLimit(1)
                                Text(helper.kind.text)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(muted)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text(shortMemory(helper.process.memory))
                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(muted)
                            }
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if ticked.contains(helper.id) { ticked.remove(helper.id) }
                                else { ticked.insert(helper.id) }
                            }
                            .overlay(alignment: .bottom) {
                                if idx < model.idleHelpers.count - 1 {
                                    Rectangle().fill(rule).frame(height: 1)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, compact && !isExpanded ? 8 : 10)
            .paperSheet(accent: isHeavy ? Surface.warn(scheme) : nil)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .confirmationDialog("Quit \(chosen.count) tools?", isPresented: $isAsking) {
                Button("Quit", role: .destructive) { quitChosen() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("They are asked to quit. Anything they have not saved is lost.")
            }
            .onChange(of: model.idleHelpers) { ticked.formIntersection(model.idleHelpers.map(\.id)) }
        }
    }

    private var compactSummary: String {
        let count = model.idleHelpers.count
        return count == 1
            ? String(localized: "1 forgotten background tool")
            : String(localized: "\(count) forgotten background tools")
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
