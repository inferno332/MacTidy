// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

struct StopRequest {
    let name: String
    let process: RunningProcess
    let force: Bool
}

extension View {
    /// The one question asked before any process is ended.
    func stopConfirmation(_ request: Binding<StopRequest?>, model: ProcessesModel) -> some View {
        let title = request.wrappedValue.map { $0.force ? String(localized: "Force quit “\($0.name)”?") : String(localized: "Quit “\($0.name)”?") } ?? ""
        return confirmationDialog(title, isPresented: request.isPresent, presenting: request.wrappedValue) { item in
            Button(item.force ? "Force Quit" : "Quit", role: .destructive) {
                Task { await model.stop(item.process, force: item.force) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            if item.force {
                Text("Unsaved changes will be lost.")
            } else if item.process.appURL != nil {
                Text("The app may ask you to save changes first.")
            } else {
                Text("The process may reopen by itself if another app needs it.")
            }
        }
    }
}
