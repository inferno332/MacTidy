// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyArt
import RolyCore

extension CleanScope {
    var title: String {
        switch self {
        case .caches: String(localized: "System & App Caches")
        case .builds: String(localized: "Build & Dev Folders")
        case .leftovers: String(localized: "Removed App Leftovers")
        case .files: String(localized: "Duplicates & Large Files")
        case .installers: String(localized: "Installers & Old Sessions")
        }
    }

    /// For the label on the object in the scene.
    var shortTitle: String {
        switch self {
        case .caches: String(localized: "Caches")
        case .builds: String(localized: "Dev folders")
        case .leftovers: String(localized: "Leftovers")
        case .files: String(localized: "Large files")
        case .installers: String(localized: "Installers & AI")
        }
    }

    var note: String {
        switch self {
        case .caches: String(localized: "Browser, Xcode and app caches that rebuild safely on next launch.")
        case .builds: String(localized: "DerivedData, SwiftPM caches and stale project build artifacts.")
        case .leftovers: String(localized: "Support folders and preferences left behind by deleted apps.")
        case .files: String(localized: "Exact copies, and big files you have not opened in 3 months.")
        case .installers: String(localized: "Old disk images, package installers and aged AI coding sessions.")
        }
    }

    var tag: String {
        switch self {
        case .caches, .builds: String(localized: "Rebuilt automatically")
        case .leftovers, .files, .installers: String(localized: "Review first")
        }
    }

    /// The object that stands for it in the scene.
    var spot: CottonPackingStage.Spot {
        switch self {
        case .caches: .upperScroll
        case .builds: .gear
        case .leftovers: .lint
        case .files: .cards
        case .installers: .lowerScroll
        }
    }

    init?(_ spot: CottonPackingStage.Spot) {
        guard let scope = Self.allCases.first(where: { $0.spot == spot }) else { return nil }
        self = scope
    }
}
