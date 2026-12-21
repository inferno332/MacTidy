// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What a global shortcut does.
public enum ShortcutAction: String, CaseIterable, Identifiable, Sendable {
    case openWindow, keepAwake, cleanScreen
    public var id: Self { self }
}

/// A key with modifiers. The modifier bits are Carbon's, which `RegisterEventHotKey` takes.
public struct KeyShortcut: Codable, Equatable, Sendable {
    public static let command: UInt32 = 1 << 8, shift: UInt32 = 1 << 9
    public static let option: UInt32 = 1 << 11, control: UInt32 = 1 << 12
    private static let all = [control, option, shift, command]

    public let keyCode: UInt32
    public let modifiers: UInt32
    /// The key as typed, for display.
    public let key: String

    public init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers & Self.all.reduce(0, |)
        self.key = key
    }

    /// One modifier is too easy to hit while typing, so a shortcut needs two.
    public var isAllowed: Bool { Self.all.filter { modifiers & $0 != 0 }.count >= 2 }

    public var display: String {
        zip(Self.all, ["⌃", "⌥", "⇧", "⌘"]).filter { modifiers & $0.0 != 0 }.map(\.1).joined() + key.uppercased()
    }
}

/// Keeps each action's shortcut. All are off until the user records one.
public struct ShortcutStore {
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    private func key(_ action: ShortcutAction) -> String { "shortcut.\(action.rawValue)" }

    public func shortcut(for action: ShortcutAction) -> KeyShortcut? {
        defaults.data(forKey: key(action)).flatMap { try? JSONDecoder().decode(KeyShortcut.self, from: $0) }
    }

    public func set(_ shortcut: KeyShortcut?, for action: ShortcutAction) {
        defaults.set(shortcut.flatMap { try? JSONEncoder().encode($0) }, forKey: key(action))
    }

    /// Another action of ours that already uses this shortcut.
    public func clash(of shortcut: KeyShortcut, for action: ShortcutAction) -> ShortcutAction? {
        ShortcutAction.allCases.first { $0 != action && self.shortcut(for: $0) == shortcut }
    }
}
