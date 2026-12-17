// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

struct AlwaysSkipSettings: View {
    @State private var paths: [String] = []
    @State private var error: String?
    private let store = ProtectedPaths()

    var body: some View {
        Form {
            Section {
                if paths.isEmpty { Text("Nothing here yet. Drop files or folders here, or add them below.").foregroundStyle(.secondary) }
                ForEach(paths, id: \.self) { path in
                    AlwaysSkipRow(path: path) { save(store.load().filter { $0 != path }) }
                }
                Button("Add Folder or File…", action: choose)
            } footer: {
                Text(error ?? String(localized: "MacTidy never moves these items, even if you select them by mistake. This covers Clean Up, Uninstall Apps, Disk Usage and Maintenance."))
            }
        }
        .formStyle(.grouped)
        .frame(minHeight: 220)
        .dropDestination(for: URL.self) { urls, _ in add(urls) }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in load() }
    }

    private func load() { paths = ProtectedPaths.byName(store.load()) }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Add")
        if panel.runModal() == .OK { add(panel.urls) }
    }

    @discardableResult private func add(_ urls: [URL]) -> Bool {
        let files = urls.filter(\.isFileURL).map(\.path)
        guard !files.isEmpty else { return false }
        // The Clean Up page can add to the list while this window is open.
        save(store.load() + files)
        return true
    }

    private func save(_ new: [String]) {
        do {
            try store.save(new)
            error = nil
        } catch { self.error = error.localizedDescription }
        load()
    }
}

private struct AlwaysSkipRow: View {
    let path: String
    let remove: () -> Void

    var body: some View {
        let isMissing = !FileManager.default.fileExists(atPath: path), parent = (path as NSString).deletingLastPathComponent
        LabeledContent {
            HStack {
                Button("Show in Finder", systemImage: "folder", action: showInFinder).disabled(isMissing).help("Show in Finder")
                Button("Remove from List", systemImage: "minus.circle", action: remove).help("Remove from List")
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
        } label: {
            Text((path as NSString).lastPathComponent).lineLimit(1).truncationMode(.middle)
            Text((parent as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
            if isMissing { Label("Not found. It may have been moved, or its disk is not connected.", systemImage: "questionmark.circle") }
        }
        .help(path)
        .contextMenu { Button("Show in Finder", action: showInFinder).disabled(isMissing) }
    }

    private func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)]) }
}
