// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The two switches behind System Settings > Desktop & Dock > "Show Items: On Desktop"
/// and "Widgets: On Desktop". They are the same on macOS 14 and later.
public struct DesktopSwitches: Codable, Equatable, Sendable {
    public static let domain = "com.apple.WindowManager"
    public static let iconsKey = "StandardHideDesktopIcons"
    public static let widgetsKey = "StandardHideWidgets"

    /// What the user had before MacTidy hid anything. Nil means the key was not set.
    public var icons: Bool?
    public var widgets: Bool?

    public init(icons: Bool?, widgets: Bool?) {
        self.icons = icons
        self.widgets = widgets
    }

    /// Reads the current values, which may be unset.
    public static func current() -> DesktopSwitches {
        CFPreferencesAppSynchronize(domain as CFString)
        func value(_ key: String) -> Bool? { CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? Bool }
        return DesktopSwitches(icons: value(iconsKey), widgets: value(widgetsKey))
    }

    public var hidesIcons: Bool { icons == true }

    /// `defaults` arguments that hide the icons and the widgets.
    public static let hideCommands: [[String]] = [iconsKey, widgetsKey].map { ["write", domain, $0, "-bool", "true"] }

    /// `defaults` arguments that bring back exactly these values: a key that was not set is removed again.
    public var restoreCommands: [[String]] {
        [(Self.iconsKey, icons), (Self.widgetsKey, widgets)].map { key, value in
            value.map { ["write", Self.domain, key, "-bool", $0 ? "true" : "false"] } ?? ["delete", Self.domain, key]
        }
    }

    /// For an icon switch that was set outside MacTidy: show the icons and leave the widgets as they are.
    public static let showIconsCommand = ["write", domain, iconsKey, "-bool", "false"]
}

/// How long Clean Screen stays black.
public enum CleanScreenDuration: Int, CaseIterable, Sendable {
    case oneMinute = 60, twoMinutes = 120, fiveMinutes = 300, untilExit = 0

    /// Even when the user leaves it open, the screen comes back after this long.
    public static let hardLimit: TimeInterval = 30 * 60

    public var limit: TimeInterval { self == .untilExit ? Self.hardLimit : TimeInterval(rawValue) }
}
