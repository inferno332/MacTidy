// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// After how many days a session is old. Nil when sessions are not listed.
enum SessionAge {
    /// Turning sessions off keeps the number, which Settings shows too.
    static var saved: Int? {
        get {
            let days = UserDefaults.standard.integer(forKey: "sessionDays")
            return UserDefaults.standard.bool(forKey: "hidesSessions") ? nil : days > 0 ? days : 60
        }
        set {
            UserDefaults.standard.set(newValue == nil, forKey: "hidesSessions")
            if let newValue { UserDefaults.standard.set(newValue, forKey: "sessionDays") }
        }
    }
}

/// Chooses which AI sessions count as old. Nil lists none.
struct SessionAgeMenu: View {
    static let choices = [30, 60, 90, 180]
    let days: Int?
    let change: (Int?) -> Void

    var body: some View {
        Picker("Show sessions older than", selection: Binding(get: { days }, set: { change($0) })) {
            ForEach(Self.choices, id: \.self) { Text("Older than \($0) days").tag(Int?.some($0)) }
            Divider()
            Text("Off").tag(Int?.none)
        }
        .labelsHidden().controlSize(.small).fixedSize()
        .help("Choose which sessions are listed. Only this group is searched again.")
    }
}
