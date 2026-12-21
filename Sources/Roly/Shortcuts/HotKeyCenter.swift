// SPDX-License-Identifier: GPL-3.0-or-later
import Carbon.HIToolbox
import Foundation
import RolyCore

/// Registers the global shortcuts with the system. Needs no permission.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()
    private var references: [ShortcutAction: EventHotKeyRef] = [:]
    private var handlers: [ShortcutAction: () -> Void] = [:]
    private var isHandlerInstalled = false
    private let store = ShortcutStore()
    private static let signature: OSType = 0x4D54_4459

    /// Sets what each action does and registers the saved shortcuts. Safe to call again.
    func start(handlers: [ShortcutAction: () -> Void]) {
        guard self.handlers.isEmpty else { return }
        self.handlers = handlers
        installHandler()
        for action in ShortcutAction.allCases { if let shortcut = store.shortcut(for: action) { _ = register(shortcut, for: action) } }
    }

    /// Nil when it worked, else what to tell the user.
    func change(_ shortcut: KeyShortcut?, for action: ShortcutAction) -> String? {
        if let shortcut {
            guard shortcut.isAllowed else { return String(localized: "Use at least two of Control, Option, Shift and Command.") }
            if let other = store.clash(of: shortcut, for: action) {
                return String(localized: "\(shortcut.display) is already used for “\(other.title)”.")
            }
        }
        unregister(action)
        if let shortcut, let failure = register(shortcut, for: action) {
            restore(action)
            return failure
        }
        store.set(shortcut, for: action)
        return nil
    }

    private func restore(_ action: ShortcutAction) {
        if let saved = store.shortcut(for: action) { _ = register(saved, for: action) }
    }

    private func register(_ shortcut: KeyShortcut, for action: ShortcutAction) -> String? {
        let index = UInt32(ShortcutAction.allCases.firstIndex(of: action) ?? 0)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, EventHotKeyID(signature: Self.signature, id: index),
                                         GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference else {
            return status == OSStatus(eventHotKeyExistsErr)
                ? String(localized: "Another app already uses \(shortcut.display). Choose different keys.")
                : String(localized: "macOS could not set \(shortcut.display) (error \(status)).")
        }
        references[action] = reference
        return nil
    }

    private func unregister(_ action: ShortcutAction) {
        if let reference = references.removeValue(forKey: action) { UnregisterEventHotKey(reference) }
    }

    private func installHandler() {
        guard !isHandlerInstalled else { return }
        isHandlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            Task { @MainActor in HotKeyCenter.shared.fire(index: Int(id.id)) }
            return noErr
        }, 1, &spec, nil, nil)
    }

    private func fire(index: Int) {
        guard ShortcutAction.allCases.indices.contains(index) else { return }
        handlers[ShortcutAction.allCases[index]]?()
    }
}
