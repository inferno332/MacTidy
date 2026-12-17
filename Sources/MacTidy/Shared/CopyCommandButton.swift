// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Copies a command for the user to run in Terminal. MacTidy does not run it.
struct CopyCommandButton: View {
    let command: String

    var body: some View {
        Button("Copy Command") { Clipboard.copy(command) }.help(command)
    }
}
