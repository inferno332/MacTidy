// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

/// One row per action, to record or clear its global shortcut.
struct ShortcutSettings: View {
    @State private var shortcuts = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, ShortcutStore().shortcut(for: $0)) })
    @State private var message: String?

    var body: some View {
        Section {
            ForEach(ShortcutAction.allCases) { action in
                LabeledContent(action.title) {
                    HStack {
                        ShortcutRecorder(title: action.title, shortcut: shortcuts[action] ?? nil) { change($0, for: action) }.frame(width: 130, height: 22)
                        Button("Clear", systemImage: "xmark.circle.fill") { change(nil, for: action) }
                            .labelStyle(.iconOnly).buttonStyle(.borderless).disabled((shortcuts[action] ?? nil) == nil)
                    }
                    // The recorder has no text baseline of its own to line up with the title.
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                }
            }
        } header: {
            Text("Global Shortcuts")
        } footer: {
            Text(message ?? String(localized: "Work in any app. Use at least two of Control, Option, Shift and Command."))
                .foregroundStyle(message == nil ? Color.secondary : Color.red)
        }
    }

    private func change(_ shortcut: KeyShortcut?, for action: ShortcutAction) {
        message = HotKeyCenter.shared.change(shortcut, for: action)
        if message == nil { shortcuts[action] = shortcut }
    }
}
