// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

extension DiskReport.Entry {
    var sizeText: String {
        switch scanStatus {
        case .unavailable: String(localized: "Unknown")
        case .partial: "≥ \(bytes(size))"
        default: bytes(size)
        }
    }

    /// Explains a size that is not exact.
    var sizeHelp: LocalizedStringKey {
        switch scanStatus {
        case .unavailable: "macOS did not let MacTidy read this folder."
        case .partial: "Part of this folder could not be read, so it is at least this big."
        default: ""
        }
    }
}
