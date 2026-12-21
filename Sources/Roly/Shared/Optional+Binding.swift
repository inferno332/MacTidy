// SPDX-License-Identifier: GPL-3.0-or-later
extension Optional {
    /// Drives a dialog from an optional: closing it clears the value.
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
