// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Facts to paste into a bug report. Leaves out the user name and the serial number.
struct SystemReportView: View {
    static let windowID = "report"
    @Environment(LiveModel.self) private var live
    @Environment(\.colorScheme) private var scheme
    @State private var moleVersion = "…"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 8) {
                ForEach(lines, id: \.name) { line in
                    GridRow {
                        Text(line.name).foregroundStyle(Surface.muted(scheme)).gridColumnAlignment(.trailing)
                        Text(line.value).foregroundStyle(Surface.ink(scheme)).textSelection(.enabled)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Copy Report") { Clipboard.copy(lines.map { "\($0.name): \($0.value)" }.joined(separator: "\n")) }
                    .ledgerPrimaryButton(compact: true)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .background(Surface.page(scheme))
        .frame(width: 480)
        .task { moleVersion = await Self.findMole() }
    }

    private var lines: [(name: String, value: String)] {
        let info = Bundle.main.infoDictionary ?? [:], disk = live.metrics?.disk
        let advice = live.advice().map(\.title)
        return [
            ("Roly", info["CFBundleShortVersionString"] as? String ?? "–"),
            ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
            ("Mac", "\(MacModel.identifier), \(bytes(Int64(ProcessInfo.processInfo.physicalMemory)))"),
            ("Mole", moleVersion),
            ("Homebrew", UpdateChecker.hasHomebrew ? String(localized: "Installed") : String(localized: "Not installed")),
            (String(localized: "Full Disk Access"), FullDiskAccess().status().title),
            (String(localized: "Free space"), disk.map { bytes($0.free) } ?? "–"),
            (String(localized: "Condition"), advice.isEmpty ? String(localized: "No problems found") : advice.joined(separator: "; ")),
        ]
    }

    private static func findMole() async -> String {
        guard let mole = try? MoleCLI.locate() else { return String(localized: "Not installed") }
        return (try? await mole.version()) ?? String(localized: "Cannot tell")
    }
}
