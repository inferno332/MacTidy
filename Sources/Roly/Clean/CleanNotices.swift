// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// Says what a scan leaves out without the Mole command-line tool.
struct MissingMoleNotice: View {
    var forDisk = false
    private let command = "brew install mole"

    private var message: String {
        forDisk ? String(localized: "Disk Usage needs the Mole command-line tool, which is not installed. Run this in Terminal, then scan again: \(command)")
            : String(localized: "The Mole command-line tool is not installed, so caches and project build folders are left out. Everything else is still searched. To add them, run this in Terminal and scan again: \(command)")
    }

    var body: some View {
        HStack {
            ErrorBanner(message: message)
            CopyCommandButton(command: command)
        }
    }
}

/// The last move to the Trash, and how much Roly has moved in all.
struct MovedSoFar: View {
    @Environment(HistoryStore.self) private var history
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let last = history.batches.first {
            VStack(alignment: .leading, spacing: 2) {
                Text("Last moved to the Trash: \(bytes(last.size)), \(last.date, format: .dateTime.day().month().year())")
                Text("In total: \(bytes(history.total.bytes))")
            }
            .font(.callout).foregroundStyle(Surface.muted(scheme)).monospacedDigit()
        }
    }
}

/// Offers to take back the last "Always Skip".
struct SkippedNotice: View {
    let title: String
    let undo: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack {
            Label("“\(title)” will always be skipped", systemImage: "hand.raised")
                .foregroundStyle(Surface.ink(scheme))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button("Undo", action: undo).ledgerButton()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .paperSheet()
    }
}
