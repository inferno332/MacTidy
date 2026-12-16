// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

@Suite struct KeyShortcutTests {
    private func store() -> ShortcutStore {
        let name = "KeyShortcutTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return ShortcutStore(defaults: defaults)
    }

    @Test func needsTwoModifiers() {
        #expect(!KeyShortcut(keyCode: 40, modifiers: KeyShortcut.command, key: "k").isAllowed)
        #expect(!KeyShortcut(keyCode: 40, modifiers: 0, key: "k").isAllowed)
        #expect(KeyShortcut(keyCode: 40, modifiers: KeyShortcut.command | KeyShortcut.option, key: "k").isAllowed)
    }

    @Test func ignoresBitsThatAreNotModifiers() {
        #expect(KeyShortcut(keyCode: 40, modifiers: KeyShortcut.command | 1, key: "k").modifiers == KeyShortcut.command)
    }

    @Test func displaysModifiersInMenuOrder() {
        let shortcut = KeyShortcut(keyCode: 40, modifiers: KeyShortcut.command | KeyShortcut.control | KeyShortcut.shift, key: "k")
        #expect(shortcut.display == "⌃⇧⌘K")
    }

    @Test func everythingIsOffByDefault() {
        let store = store()
        #expect(ShortcutAction.allCases.allSatisfy { store.shortcut(for: $0) == nil })
    }

    @Test func savesClearsAndFindsClashes() {
        let store = store()
        let shortcut = KeyShortcut(keyCode: 40, modifiers: KeyShortcut.command | KeyShortcut.option, key: "k")
        store.set(shortcut, for: .keepAwake)
        #expect(store.shortcut(for: .keepAwake) == shortcut)
        #expect(store.clash(of: shortcut, for: .cleanScreen) == .keepAwake)
        #expect(store.clash(of: shortcut, for: .keepAwake) == nil)
        store.set(nil, for: .keepAwake)
        #expect(store.shortcut(for: .keepAwake) == nil)
    }
}
