// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

public struct InstalledApp: Identifiable, Equatable, Sendable {
    public let url: URL
    /// The file name, which data in the Library is named after.
    public let name: String
    /// The name Finder shows, when it is a different one.
    public var localizedName: String?
    public let bundleID: String
    public let version: String
    public let build: String
    public let feedURL: URL?
    public let isAppStore: Bool
    public let lastUsed: Date?
    /// The newest change to the app's own data, for when macOS has no date.
    public var lastActivity: Date?
    public var installed: Date?
    /// The Homebrew cask that installed it.
    public var cask: String?
    public var isHomebrew: Bool { cask != nil }
    public var electronFeed: ElectronFeed?
    /// On a disk other than the startup disk.
    public var isExternal = false
    /// In the home folder, outside the Applications folders.
    public var isElsewhere = false
    public var traits: Set<Trait> = []
    public var id: String { url.path }
    public var displayName: String { localizedName ?? name }

    /// Finds an app by either of its names or its identifier.
    public func matches(_ search: String) -> Bool {
        [displayName, name, bundleID].contains { $0.localizedStandardContains(search) }
    }

    /// A new version or build is a different app to measure again.
    public var cacheKey: String { "\(url.path)|\(version)|\(build)" }

    /// An identifier names files, so it is never allowed to act as a path.
    static func isIdentifier(_ id: String) -> Bool { id.wholeMatch(of: /[A-Za-z0-9-]+(\.[A-Za-z0-9_-]+)+/) != nil }

    public enum Trait: Equatable, Sendable { case browser, systemExtension, inputMethod, developerTools }
    public enum Usage: Equatable, Sendable { case recent, unused, unknown }
    public enum LastSeen: Equatable, Sendable { case opened(Date), activity(Date), unknown }

    public var lastSeen: LastSeen {
        if let lastUsed { return .opened(lastUsed) }
        return lastActivity.map(LastSeen.activity) ?? .unknown
    }

    public var lastSeenDate: Date? { lastUsed ?? lastActivity }

    /// Whether the app was used in the last six months. macOS does not know
    /// this for every app, and says nothing about one that simply stays open.
    public func usage(isRunning: Bool, now: Date = .now) -> Usage {
        // Terminal runs the compiler and git inside Xcode without ever opening it.
        if isRunning || traits.contains(.developerTools) { return .recent }
        guard let date = lastSeenDate else { return .unknown }
        let limit = Calendar.current.date(byAdding: .month, value: -6, to: now) ?? now
        return date < limit ? .unused : .recent
    }
}

public struct AppCatalog: Sendable {
    public static let defaultFolders = [URL(filePath: "/Applications"), .homeDirectory.appending(path: "Applications")]
    private let folders: [URL]
    private let library: URL
    private let homebrew: HomebrewRecord

    public init(
        folders: [URL] = defaultFolders,
        library: URL = .libraryDirectory,
        homebrew: HomebrewRecord = HomebrewRecord()
    ) {
        self.folders = folders
        self.library = library
        self.homebrew = homebrew
    }

    public func installedApps() async -> [InstalledApp] {
        let brewed = homebrew.casks()
        return folders.flatMap(appURLs).compactMap { read($0, brewed: brewed) }.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }

    /// Apps kept in other folders of the home folder, such as Downloads. Spotlight finds them, so an app
    /// missing here is no proof that it is gone.
    public func appsElsewhere(home: URL = .homeDirectory) async -> [InstalledApp] {
        let paths = await Spotlight.paths("kMDItemContentType == 'com.apple.application-bundle'", in: home.path)
        let brewed = homebrew.casks()
        return paths.filter { isElsewhere($0, home: home.path) }.compactMap { path in
            var app = read(URL(filePath: path), brewed: brewed)
            app?.isElsewhere = true
            return app
        }
    }

    /// Folders that hold apps a developer builds, or parts of other software.
    private static let workFolders: Set<String> = ["build", "dist", "deriveddata", "node_modules", "pods", "vendor", "target", "out"]

    /// Only apps the user put there: not hidden, not part of something else, and not build results.
    func isElsewhere(_ path: String, home: String) -> Bool {
        guard path.hasPrefix(home + "/"), !folders.contains(where: { path.hasPrefix($0.path + "/") }) else { return false }
        let parents = path.dropFirst(home.count + 1).split(separator: "/").dropLast().map { $0.lowercased() }
        return !parents.isEmpty && parents[0] != "library" && !parents.contains { folder in
            folder.hasPrefix(".") || Self.workFolders.contains(folder)
                || [".app", ".bundle", ".framework", ".xcarchive", ".photoslibrary"].contains { folder.hasSuffix($0) }
        }
    }

    /// Where the apps are, without reading them.
    public func appURLs() -> [URL] { folders.flatMap(appURLs) }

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

    private func read(_ url: URL, brewed: [String: String]) -> InstalledApp? {
        // Bundle caches its contents, so read the file to see updates.
        guard let data = try? Data(contentsOf: url.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = info["CFBundleIdentifier"] as? String else { return nil }
        let used = MDItemCreate(nil, url.path as CFString)
            .flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        let feed = (info["SUFeedURL"] as? String).flatMap { URL(string: $0) }
        var app = InstalledApp(
            url: url, name: url.deletingPathExtension().lastPathComponent, bundleID: id,
            version: info["CFBundleShortVersionString"] as? String ?? "",
            build: info["CFBundleVersion"] as? String ?? "",
            feedURL: feed?.scheme == "https" ? feed : nil,
            isAppStore: FileManager.default.fileExists(atPath: url.path + "/Contents/_MASReceipt/receipt"),
            lastUsed: used)
        let shown = FileManager.default.displayName(atPath: url.path).replacing(/\.app$/, with: "")
        if shown != app.name { app.localizedName = shown }
        if used == nil { app.lastActivity = latestActivity(of: id) }
        app.electronFeed = (try? String(contentsOf: url.appending(path: "Contents/Resources/app-update.yml"), encoding: .utf8)).flatMap(ElectronFeed.parse)
        let dates = try? url.resourceValues(forKeys: [.addedToDirectoryDateKey, .creationDateKey])
        app.installed = dates?.addedToDirectoryDate ?? dates?.creationDate
        app.cask = brewed[url.path] ?? brewed[url.resolvingSymlinksInPath().path]
        app.isExternal = url.resolvingSymlinksInPath().path.hasPrefix("/Volumes/")
        app.traits = Self.traits(of: url, info: info)
        if Self.providesDeveloperTools(url) { app.traits.insert(.developerTools) }
        return app
    }

    /// Whether commands such as `git` and `swift` run from inside this app, as `xcode-select -p` tells.
    /// The link exists only after a choice was made; until then macOS uses Xcode in Applications.
    static func providesDeveloperTools(_ app: URL, link: String = "/var/db/xcode_select_link") -> Bool {
        let chosen = (try? FileManager.default.destinationOfSymbolicLink(atPath: link)) ?? "/Applications/Xcode.app/Contents/Developer"
        return chosen.hasPrefix(app.path + "/")
    }

    private static func traits(of url: URL, info: [String: Any]) -> Set<InstalledApp.Trait> {
        var traits = Set<InstalledApp.Trait>()
        let schemes = (info["CFBundleURLTypes"] as? [[String: Any]] ?? []).flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        if schemes.contains(where: { $0.lowercased() == "https" }) { traits.insert(.browser) }
        if info["InputMethodConnectionName"] != nil { traits.insert(.inputMethod) }
        if FileManager.default.fileExists(atPath: url.path + "/Contents/Library/SystemExtensions") { traits.insert(.systemExtension) }
        return traits
    }

    /// The newest change to the app's own settings and state, for apps that
    /// macOS has no "last opened" date for.
    func latestActivity(of id: String) -> Date? {
        ["Containers/\(id)", "Preferences/\(id).plist", "Saved Application State/\(id).savedState", "HTTPStorages/\(id)"]
            .compactMap { try? library.appending(path: $0).resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .max()
    }

    /// Finds data that belongs to an app. Only exact identifier matches count as
    /// certain; name matches, shared containers, and data another installed copy
    /// still uses are returned for the user to decide.
    public func leftovers(of app: InstalledApp, installed: [InstalledApp]) async -> LeftoverSearch {
        guard !app.bundleID.lowercased().hasPrefix("com.apple.") else { return .init(items: [], skipped: .appleApp) }
        guard InstalledApp.isIdentifier(app.bundleID) else {
            return .init(items: [], skipped: .noIdentifier)
        }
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
                    && StartupManager.read(file, scope: .user, overrides: [:])?.program.hasPrefix(app.url.path + "/") == true
            }.map { "LaunchAgents/" + $0.lastPathComponent }
        var possible: [(String, Leftover.Reason)] = []
        if app.name.count >= 3, !others.contains(where: { $0.name == app.name }) {
            possible += ["Application Support", "Caches", "Logs"].map { ("\($0)/\(app.name)", .name) }
        }
        for folder in ["Group Containers", "Containers", "Application Scripts"] {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: library.path + "/" + folder)) ?? []
            possible += names.filter { name in
                let isShared = name.hasSuffix("." + id)
                let isExtension = name.hasPrefix(id + ".")
                    && !others.contains { name == $0.bundleID || name.hasPrefix($0.bundleID + ".") }
                return isShared || isExtension
            }.map { ("\(folder)/\($0)", .relatedIdentifier) }
        }
        var seen = Set<String>()
        let candidates = agents.map { ($0, Leftover.Reason.backgroundJob) } + exact.map { ($0, hasCopy ? .otherCopy : .identifier) } + possible
        let items: [Leftover] = candidates.compactMap { relative, reason in
            let url = library.appending(path: relative)
            guard seen.insert(relative.lowercased()).inserted,
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            let size = FileSize.allocated(at: url)
            return Leftover(path: url.path, size: size, reason: reason, caution: app.caution(forDataOfSize: size))
        }
        return .init(items: items, skipped: nil)
    }
}
