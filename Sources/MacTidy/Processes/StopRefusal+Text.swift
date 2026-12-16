// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

extension StopRefusal {
    var text: String {
        switch self {
        case .partOfMacOS: String(localized: "Part of macOS, so it cannot be quit from here.")
        case .otherUser: String(localized: "Belongs to another user, so it cannot be quit from here.")
        case .thisApp: String(localized: "This is MacTidy itself.")
        case .unknownProgram: String(localized: "macOS did not say which program this is.")
        }
    }
}
