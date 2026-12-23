// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyArt

/// The label on Roly's parcel.
extension SceneItem {
    static func packed(size: Int64) -> SceneItem {
        SceneItem(id: "selected", title: String(localized: "selected"), detail: bytes(size))
    }

    static func moved(size: Int64) -> SceneItem {
        SceneItem(id: "moved", title: String(localized: "moved to the Trash"), detail: bytes(size))
    }
}
