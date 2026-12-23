// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct AwakeMenu: View {
    /// Minutes. The menu bar item offers the same.
    static let lengths = [30, 60, 120, 300, 480]
    static func title(minutes: Int) -> String {
        minutes < 60 ? String(localized: "\(minutes) min") : String(localized: "\(minutes / 60) hr")
    }

    @Bindable var awake: KeepAwake
    @State private var isPicking = false
    @State private var time = Date.now.addingTimeInterval(3600)
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if awake.isOn {
            Button("Turn Off", action: awake.stop)
                .ledgerButton()
        } else {
            LedgerMenuButton(title: String(localized: "Turn On")) {
                ForEach(Self.lengths, id: \.self) { minutes in
                    Button(Self.title(minutes: minutes)) { awake.start(minutes: minutes) }
                }
                Button("Until…") {
                    // The page can have been open for hours.
                    time = .now.addingTimeInterval(3600)
                    isPicking = true
                }
                Divider()
                Button("Until I Turn It Off") { awake.start(minutes: nil) }
                Divider()
                Toggle("Let the screen turn off", isOn: $awake.letsScreenSleep)
            }
            .popover(isPresented: $isPicking) { picker.paperPopover() }
        }
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("Keep awake until", selection: $time, displayedComponents: .hourAndMinute)
            HStack {
                Spacer()
                Button("Cancel") { isPicking = false }.ledgerButton()
                Button("Start") {
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
                    awake.start(until: AwakePolicy.next(hour: parts.hour ?? 0, minute: parts.minute ?? 0, after: .now))
                    isPicking = false
                }
                .ledgerPrimaryButton(compact: true)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
    }
}
