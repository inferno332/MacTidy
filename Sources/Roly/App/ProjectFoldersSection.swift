// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Where Clean Up looks for project build folders. The list is Mole's own
/// file, so `mo purge` in Terminal uses it too.
struct ProjectFoldersSection: View {
    @State private var paths: [String] = []
    @State private var error: String?
    private let store = PurgePaths()

    var body: some View {
        Section {
            if paths.isEmpty { Text("None chosen. The command-line tool looks for project folders by itself.").foregroundStyle(.secondary) }
            ForEach(paths, id: \.self) { path in
                SavedPathRow(path: path) { save(store.read().filter { $0 != path }) }
            }
            Button("Add Folder…", action: choose)
        } header: {
            Text("Project Folders")
        } footer: {
            Text(error ?? String(localized: "Clean Up looks for build folders, such as node_modules, inside these folders. The command-line tool uses the same list."))
        }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in load() }
    }

    private func load() { paths = store.read() }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Add")
        if panel.runModal() == .OK { save(store.read() + panel.urls.map(\.path)) }
    }

    private func save(_ new: [String]) {
        do {
            try store.write(new)
            error = nil
        } catch { self.error = error.localizedDescription }
        load()
    }
}
