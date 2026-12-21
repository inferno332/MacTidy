// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import RolyCore

extension AppOrder {
    var title: String {
        switch self {
        case .name: String(localized: "Name")
        case .size: String(localized: "Size")
        case .lastUsed: String(localized: "Last Used")
        case .installed: String(localized: "Date Installed")
        }
    }
}

extension AppFilter {
    var title: String {
        switch self {
        case .all: String(localized: "All Apps")
        case .unused: String(localized: "Not Used in 6 Months")
        case .openNow: String(localized: "Open Now")
        case .homebrew: String(localized: "Homebrew")
        case .appStore: String(localized: "App Store")
        case .otherDisks: String(localized: "Other Disks")
        case .elsewhere: String(localized: "Outside Applications")
        }
    }
}

/// Sort and filter controls for the app list.
struct AppsListOptions: ToolbarContent {
    @Binding var order: AppOrder
    @Binding var ascending: Bool
    @Binding var filter: AppFilter

    var body: some ToolbarContent {
        ToolbarItemGroup {
            Picker("Filter", selection: $filter) {
                ForEach(AppFilter.allCases) { Text($0.title) }
            }
            .help("Show only some of the apps")
            Picker("Sort", selection: $order) {
                ForEach(AppOrder.allCases) { Text($0.title) }
            }
            .help("Change the order of the app list")
            // Big and new apps first; names from A, and the longest unused first.
            .onChange(of: order) { ascending = order == .name || order == .lastUsed }
            Button(ascending ? "Ascending" : "Descending", systemImage: ascending ? "arrow.up" : "arrow.down") { ascending.toggle() }
                .help("Reverse the order of the app list")
        }
    }
}
