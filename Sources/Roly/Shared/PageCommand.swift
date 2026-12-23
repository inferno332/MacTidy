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
    @Entry var toggleScene: PageCommand?
}

extension View {
    /// Registers the page's refresh command for the menu bar and ⌘R without adding a native macOS toolbar.
    func refreshCommand(_ title: String, isEnabled: Bool, run: @escaping @MainActor () -> Void) -> some View {
        focusedSceneValue(\.refresh, PageCommand(title: title, isEnabled: isEnabled, run: run))
    }
}
