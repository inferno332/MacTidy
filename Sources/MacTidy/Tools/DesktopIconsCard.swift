// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Hides the icons and widgets on the desktop with the switches of System Settings.
/// Restarting Finder is the way back for when macOS does not apply them at once.
struct DesktopIconsCard: View {
    let model: ToolsModel
    @State private var isAsking = false

    var body: some View {
        ToolCard(title: String(localized: "Desktop Icons"), note: model.hidesDesktop ? String(localized: "Hidden. The files are still in your Desktop folder.") : String(localized: "Hide them while you share your screen."),
                 symbol: "menubar.dock.rectangle", color: .softViolet) {
            Button(model.hidesDesktop ? "Show…" : "Hide…") { isAsking = true }.ledgerButton()
        }
        .confirmationDialog(model.hidesDesktop ? "Show desktop icons again?" : "Hide desktop icons?", isPresented: $isAsking) {
            Button(model.hidesDesktop ? "Show" : "Hide") { Task { await model.setDesktopHidden(!model.hidesDesktop) } }
            if !model.hidesDesktopWithFinder {
                Button("Restart Finder Instead") { Task { await model.setDesktopHidden(!model.hidesDesktop, usingFinder: true) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private var message: String {
        if model.hidesDesktopWithFinder { return String(localized: "Finder will restart and its open windows will close.") }
        return model.hidesDesktop
            ? String(localized: "This puts back the icons and widgets as they were before. If they do not come back, choose Restart Finder Instead. It closes open Finder windows.")
            : String(localized: "This uses the same switches as System Settings, under Desktop & Dock, and should apply at once. If your icons stay, choose Restart Finder Instead. It closes open Finder windows.")
    }
}
