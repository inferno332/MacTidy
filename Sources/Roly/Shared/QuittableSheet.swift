// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

extension View {
    /// Lets Roly quit while this sheet is open. By default an open sheet refuses it, which also
    /// stops the Mac from shutting down. Only for sheets that hold nothing to lose.
    func quittableSheet() -> some View { background { SheetWindowReader() } }
}

private struct SheetWindowReader: NSViewRepresentable {
    final class Reader: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.preventsApplicationTerminationWhenModal = false
        }
    }

    func makeNSView(context: Context) -> Reader { Reader() }
    func updateNSView(_: Reader, context: Context) {}
}
