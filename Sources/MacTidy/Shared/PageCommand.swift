// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// What the visible page offers to the menu bar.
struct PageCommand {
    let title: String
    let isEnabled: Bool
    let run: @MainActor () -> Void
}

extension FocusedValues {
    @Entry var page: Binding<Page>?
    @Entry var refresh: PageCommand?
    @Entry var trash: PageCommand?
}

extension View {
    /// One refresh action in both places: the toolbar and the menu bar.
    func refreshCommand(_ title: String, isEnabled: Bool, run: @escaping @MainActor () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(title, systemImage: "arrow.clockwise", action: run)
                    .help("\(title) (⌘R)")
                    .disabled(!isEnabled)
            }
        }
        .focusedSceneValue(\.refresh, PageCommand(title: title, isEnabled: isEnabled, run: run))
    }
}
