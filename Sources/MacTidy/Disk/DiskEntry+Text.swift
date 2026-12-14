// SPDX-License-Identifier: GPL-3.0-or-later
import TidyCore

extension DiskReport.Entry {
    var sizeText: String {
        switch scanStatus {
        case .unavailable: String(localized: "Unknown")
        case .partial: "≥ \(bytes(size))"
        default: bytes(size)
        }
    }
}
