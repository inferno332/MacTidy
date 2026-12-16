// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Copies a command for the user to run in Terminal. MacTidy does not run it.
struct CopyCommandButton: View {
    let command: String

    var body: some View {
        Button("Copy Command") { NSPasteboard.general.copy(command) }.help(command)
    }
}

extension NSPasteboard {
    func copy(_ text: String) {
        clearContents()
        setString(text, forType: .string)
    }
}
