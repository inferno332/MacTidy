// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// After how many days a session is old. Nil when sessions are not listed.
enum SessionAge {
    static let daysKey = "sessionDays", hiddenKey = "hidesSessions"

    /// Turning sessions off keeps the number, which Settings shows too.
    static var saved: Int? {
        get {
            let days = UserDefaults.standard.integer(forKey: daysKey)
            return UserDefaults.standard.bool(forKey: hiddenKey) ? nil : days > 0 ? days : 60
        }
        set {
            UserDefaults.standard.set(newValue == nil, forKey: hiddenKey)
            if let newValue { UserDefaults.standard.set(newValue, forKey: daysKey) }
        }
    }
}

/// Chooses which AI sessions count as old. Nil lists none.
struct SessionAgeMenu: View {
    static let choices = [30, 60, 90, 180]
    let days: Int?
    let change: (Int?) -> Void

    var body: some View {
        LedgerMenuButton(title: title) {
            ForEach(Self.choices, id: \.self) { choice in
                Button {
                    change(choice)
                } label: {
                    let label = String(localized: "Older than \(choice) days")
                    if days == choice { Label(label, systemImage: "checkmark") } else { Text(label) }
                }
            }
            Divider()
            Button {
                change(nil)
            } label: {
                let label = String(localized: "Off")
                if days == nil { Label(label, systemImage: "checkmark") } else { Text(label) }
            }
        }
        .accessibilityLabel(Text("Show sessions older than"))
        .help("Choose which sessions are listed. Only this group is searched again.")
    }

    private var title: String {
        days.map { String(localized: "Older than \($0) days") } ?? String(localized: "Off")
    }
}
