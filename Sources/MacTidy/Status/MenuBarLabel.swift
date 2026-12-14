// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct MenuBarLabel: View {
    @Environment(LiveModel.self) private var live
    var body: some View {
        Image(systemName: "gauge.with.dots.needle.50percent").accessibilityLabel(Text(verbatim: "MacTidy"))
        if !live.menuText.isEmpty { Text(live.menuText).monospacedDigit() }
    }
}
