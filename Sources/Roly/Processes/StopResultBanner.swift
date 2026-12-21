// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// What came of the last quit, when it is more than a failure.
struct StopResultBanner: View {
    let model: ProcessesModel
    @Binding var request: StopRequest?
    var padding: CGFloat = 14

    var body: some View {
        switch model.stopResult {
        case let .quit(name):
            row { Label("\(name) quit.", systemImage: "checkmark.circle.fill").symbolRenderingMode(.multicolor) }
        case let .stillOpen(process):
            row {
                ErrorBanner(message: String(localized: "\(process.name) is still open. It may be asking you to save."))
                if let app = NSRunningApplication(processIdentifier: process.pid) {
                    Button("Show App") { app.activate() }
                }
                Button("Force Quit…") { request = .init(name: process.name, process: process, force: true) }
            }
        case .failed, nil:
            EmptyView()
        }
    }

    private func row(@ViewBuilder _ content: () -> some View) -> some View {
        HStack {
            content()
            Spacer(minLength: 0)
            Button("Dismiss", systemImage: "xmark") { model.dismissResult() }.labelStyle(.iconOnly).buttonStyle(.borderless)
        }
        .padding(padding)
    }
}
