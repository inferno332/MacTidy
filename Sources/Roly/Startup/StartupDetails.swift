// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// What an item is and how it starts, read from its launch file.
struct StartupDetails: View {
    let item: StartupItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.displayName).font(.headline)
            ForEach(starts, id: \.self) { Label($0, systemImage: "clock") }
            if !item.behavior.arguments.isEmpty {
                section("Command", item.behavior.command)
            }
            section("Launch file", item.file.path)
            // Without arguments, the command is only the program again.
            if !item.program.isEmpty, item.program != item.behavior.command { section("Program", item.program) }
            if !item.behavior.watchedPaths.isEmpty { section("Watches", item.behavior.watchedPaths.joined(separator: "\n")) }
        }
        .padding(16)
        .frame(width: 360, alignment: .leading)
    }

    private var starts: [String] {
        let behavior = item.behavior
        var lines: [String] = []
        if behavior.runsAtLoad { lines.append(String(localized: "Runs when you log in")) }
        if let seconds = behavior.interval {
            let time = Duration.seconds(seconds).formatted(.units(allowed: [.days, .hours, .minutes, .seconds], width: .wide))
            lines.append(String(localized: "Runs every \(time)"))
        }
        if !behavior.watchedPaths.isEmpty { lines.append(String(localized: "Runs when watched files change")) }
        if behavior.runsOnSchedule { lines.append(String(localized: "Runs at set times")) }
        if behavior.keepsAlive { lines.append(String(localized: "Starts again whenever it stops")) }
        if behavior.isOnDemand { lines.append(String(localized: "Runs only when another program asks for it")) }
        return lines
    }

    private func section(_ title: LocalizedStringKey, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text).font(.callout.monospaced()).textSelection(.enabled)
        }
    }
}

extension StartupItem {
    /// The program, when it is a file that exists.
    var programURL: URL? {
        program.hasPrefix("/") && FileManager.default.fileExists(atPath: program) ? URL(filePath: program) : nil
    }
}
