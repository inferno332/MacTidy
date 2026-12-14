// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

public struct InstalledApp: Identifiable, Equatable, Sendable {
    public let url: URL
    public let name: String
    public let bundleID: String
    public let version: String
    public let build: String
    public let feedURL: URL?
    public let isAppStore: Bool
    public let lastUsed: Date?
    public var id: String { url.path }

    public enum Usage: Equatable, Sendable { case recent, unused, unknown }

    /// Whether the app was opened in the last six months. macOS does not know
    /// this for every app, and says nothing about one that simply stays open.
    public func usage(isRunning: Bool, now: Date = .now) -> Usage {
        if isRunning { return .recent }
        guard let lastUsed else { return .unknown }
        let limit = Calendar.current.date(byAdding: .month, value: -6, to: now) ?? now
        return lastUsed < limit ? .unused : .recent
    }
}

public struct Leftover: Identifiable, Equatable, Sendable {
    public let path: String
    public let size: Int64
    /// True when the location is named after the app's own identifier.
    public let isCertain: Bool
    public var id: String { path }
}

public struct AppCatalog: Sendable {
    private let folders: [URL]
    private let library: URL

    public init(
        folders: [URL] = [URL(filePath: "/Applications"), .homeDirectory.appending(path: "Applications")],
        library: URL = .libraryDirectory
    ) {
        self.folders = folders
        self.library = library
    }

    public func installedApps() async -> [InstalledApp] {
        folders.flatMap(appURLs).compactMap(read).sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private func appURLs(in folder: URL) -> [URL] {
        let walker = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsPackageDescendants, .skipsHiddenFiles])
        var apps: [URL] = []
        while let url = walker?.nextObject() as? URL {
            if url.pathExtension == "app" {
                // Safari and other system apps only appear to be in this folder.
                let real = url.resolvingSymlinksInPath().path
                if !real.hasPrefix("/System/") { apps.append(url) }
                walker?.skipDescendants()
            } else if (walker?.level ?? 0) >= 2 {
                walker?.skipDescendants()
            }
        }
        return apps
    }

    private func read(_ url: URL) -> InstalledApp? {
        // Bundle caches its contents, so read the file to see updates.
        guard let data = try? Data(contentsOf: url.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = info["CFBundleIdentifier"] as? String else { return nil }
        let used = MDItemCreate(nil, url.path as CFString)
            .flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        let feed = (info["SUFeedURL"] as? String).flatMap { URL(string: $0) }
        return InstalledApp(
            url: url, name: url.deletingPathExtension().lastPathComponent, bundleID: id,
            version: info["CFBundleShortVersionString"] as? String ?? "",
            build: info["CFBundleVersion"] as? String ?? "",
            feedURL: feed?.scheme == "https" ? feed : nil,
            isAppStore: FileManager.default.fileExists(atPath: url.path + "/Contents/_MASReceipt/receipt"),
            lastUsed: used)
    }

    /// Finds data that belongs to an app. Only exact identifier matches count as
    /// certain; name matches, shared containers, and data another installed copy
    /// still uses are returned for the user to decide.
    public func leftovers(of app: InstalledApp, installed: [InstalledApp]) async -> [Leftover] {
        guard app.bundleID.wholeMatch(of: /[A-Za-z0-9-]+(\.[A-Za-z0-9_-]+)+/) != nil,
              !app.bundleID.lowercased().hasPrefix("com.apple.") else { return [] }
        let id = app.bundleID
        let others = installed.filter { $0.id != app.id }
        let hasCopy = others.contains { $0.bundleID.lowercased() == id.lowercased() }

        let exact = [
            "Containers/\(id)", "Caches/\(id)", "HTTPStorages/\(id)", "HTTPStorages/\(id).binarycookies",
            "WebKit/\(id)", "Preferences/\(id).plist", "Saved Application State/\(id).savedState",
            "Application Scripts/\(id)", "Application Support/\(id)", "Logs/\(id)", "LaunchAgents/\(id).plist",
        ]
        // Background jobs that start a program inside the app, whatever their name.
        let agents = ((try? FileManager.default.contentsOfDirectory(
            at: library.appending(path: "LaunchAgents"), includingPropertiesForKeys: nil)) ?? []).filter { file in
                file.pathExtension == "plist"
                    && StartupManager.read(file, scope: .user, disabled: [])?.program.hasPrefix(app.url.path + "/") == true
            }.map { "LaunchAgents/" + $0.lastPathComponent }
        var possible: [String] = []
        if app.name.count >= 3, !others.contains(where: { $0.name == app.name }) {
            possible += ["Application Support", "Caches", "Logs"].map { "\($0)/\(app.name)" }
        }
        for folder in ["Group Containers", "Containers", "Application Scripts"] {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: library.path + "/" + folder)) ?? []
            possible += names.filter { name in
                let isShared = name.hasSuffix("." + id)
                let isExtension = name.hasPrefix(id + ".")
                    && !others.contains { name == $0.bundleID || name.hasPrefix($0.bundleID + ".") }
                return isShared || isExtension
            }.map { "\(folder)/\($0)" }
        }
        var seen = Set<String>()
        return (agents.map { ($0, true) } + exact.map { ($0, !hasCopy) } + possible.map { ($0, false) }).compactMap { relative, certain in
            let url = library.appending(path: relative)
            guard seen.insert(relative.lowercased()).inserted,
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return Leftover(path: url.path, size: FileSize.allocated(at: url), isCertain: certain)
        }
    }
}
