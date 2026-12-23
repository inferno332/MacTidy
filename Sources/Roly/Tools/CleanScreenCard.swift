// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct CleanScreenCard: View {
    @AppStorage("cleanScreenDuration") private var choice = CleanScreenDuration.twoMinutes
    @State private var isAllowed = KeyboardTap.isAllowed
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let muted = Surface.muted(scheme)

        ToolCard(title: String(localized: "Clean Screen"), note: String(localized: "Blacks out the screen and locks the keys so you can wipe them. Hold Esc to exit."),
                 symbol: "display", color: .softBlue) {
            Button("Start") { CleanScreen.shared.start() }
                .ledgerButton()
        } content: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    Text("Ends after")
                        .font(.system(size: 11.5))
                        .foregroundStyle(muted)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 8)
                    LedgerSegmentedControl(
                        selection: $choice,
                        options: CleanScreenDuration.allCases.map { ($0, $0.title) }
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Ends after")
                        .font(.system(size: 11.5))
                        .foregroundStyle(muted)
                    LedgerSegmentedControl(
                        selection: $choice,
                        options: CleanScreenDuration.allCases.map { ($0, $0.title) }
                    )
                }
            }
            .help("Without a time limit it still ends after 30 minutes")

            HStack {
                Text(isAllowed
                     ? "Brightness, volume and function keys are locked too."
                     : "Allow Accessibility to also lock brightness, volume and function keys.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(muted)
                Spacer()
                if !isAllowed { Button("Allow Accessibility…", action: KeyboardTap.askForPermission).ledgerButton() }
            }
        }
        // The user grants it in System Settings, then comes back.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isAllowed = KeyboardTap.isAllowed
        }
    }
}

extension CleanScreenDuration {
    var title: String {
        switch self {
        case .oneMinute: String(localized: "1 minute")
        case .twoMinutes: String(localized: "2 minutes")
        case .fiveMinutes: String(localized: "5 minutes")
        case .untilExit: String(localized: "Until I exit")
        }
    }
}
