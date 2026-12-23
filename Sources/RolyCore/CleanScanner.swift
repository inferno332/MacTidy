// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

public struct CleanScanner: Sendable {
    let home: String
    public init(home: String = URL.homeDirectory.path) { self.home = home }

    public func caches(from entries: [PreviewEntry]) -> [CleanItem] {
        // Emptying the Trash is permanent, so that stays in Finder.
        let usable = entries.filter { !$0.path.hasPrefix(home + "/.Trash/") }
        let groups = Dictionary(grouping: usable) { entry in
            GroupKey(category: category(entry), location: groupLocation(entry.path))
        }
        return groups.map { key, entries in
            CleanItem(
                category: key.category, title: title(key.location), location: key.location,
                requests: entries.map { .init(path: $0.path, size: $0.size, purpose: .cache) })
        }
        .sorted { $0.size > $1.size }
    }

    public func projects(from entries: [PreviewEntry]) -> [CleanItem] {
        entries.map { entry in
            let parts = entry.path.split(separator: "/")
            return CleanItem(
                category: .project, title: parts.suffix(2).joined(separator: "/"), location: entry.path,
                requests: [.init(path: entry.path, size: entry.size, purpose: .userFile)])
        }
        .sorted { $0.size > $1.size }
    }

    /// Installer files nobody touched lately, so a fresh download is left alone.
    public func installers(installed: [InstalledApp] = [], unusedFor days: Int = 14, now: Date = .now) async -> [CleanItem] {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        let types: Set<String> = ["dmg", "pkg", "iso", "xip", "mpkg"]
        return ["Downloads", "Desktop"].flatMap { folder in
            files(in: URL(filePath: home).appending(path: folder), depth: 2) { types.contains($0.pathExtension.lowercased()) }
        }
        .filter { Self.isUnused($0, since: limit) }
        .map { file in
            var item = single(file, category: .installer)
            item.isInstalled = installed.contains { Self.isInstaller(file.lastPathComponent, for: $0.name) }
            return item
        }
        .sorted { $0.size > $1.size }
    }

    /// Compares names without the version and platform: `Keka-1.4-arm64.dmg` installs Keka.
    static func isInstaller(_ file: String, for app: String) -> Bool {
        func words(_ name: String) -> [String] {
            name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        }
        let extra = /v?[0-9]+[a-z]?[0-9]*|mac|macos|osx|darwin|arm64|aarch64|x64|x86|intel|apple|silicon|universal|installer|setup|latest/
        let name = words((file as NSString).deletingPathExtension).filter { $0.wholeMatch(of: extra) == nil }.joined()
        return !name.isEmpty && name == words(app).joined()
    }

    /// True when the file was added, changed and last opened before `limit`.
    private static func isUnused(_ file: URL, since limit: Date) -> Bool {
        let dates = try? file.resourceValues(forKeys: [.contentModificationDateKey, .addedToDirectoryDateKey])
        let used = MDItemCreate(nil, file.path as CFString).flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        let latest = [dates?.contentModificationDate, dates?.addedToDirectoryDate, used].compactMap(\.self).max()
        return latest.map { $0 < limit } ?? false
    }

    private static let largeTypes: Set<String> = [
        "mov", "mp4", "m4v", "mkv", "avi", "webm", "wav", "aiff", "flac", "zip", "rar", "7z", "gz", "tgz", "bz2", "xz",
        "tar", "deb", "ipa", "apk", "ipsw", "gguf", "safetensors", "ckpt", "pt", "psd", "sketch", "vmdk", "ova", "qcow2",
    ]

    /// Big stand-alone files nobody opened lately. Spotlight answers this, so
    /// no folder is walked. Databases and files inside packages are left out.
    public func largeFiles(minimum: Int64 = 200_000_000, unusedFor days: Int = 90, now: Date = .now) async -> [CleanItem] {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        return await Spotlight.paths("kMDItemFSSize > \(minimum)", in: home)
            .filter { Self.isLargeFile($0, home: home) }
            .map { URL(filePath: $0) }
            .filter { Self.isUnused($0, since: limit) }
            .map { single($0, category: .largeFile) }
            .sorted { $0.size > $1.size }
    }

    static func isLargeFile(_ path: String, home: String) -> Bool {
        largeTypes.contains((path.lowercased() as NSString).pathExtension) && isPersonalFile(path, home: home)
    }

    /// True for a file of the user's own, not one that belongs to an app,
    /// a package or a hidden folder.
    static func isPersonalFile(_ path: String, home: String) -> Bool {
        guard path.hasPrefix(home + "/") else { return false }
        let parts = path.dropFirst(home.count + 1).split(separator: "/").map { $0.lowercased() }
        guard let name = parts.last, !(name as NSString).pathExtension.isEmpty else { return false }
        // A folder with an extension is a package, such as a photo library.
        return parts[0] != "library" && !parts.contains { $0.hasPrefix(".") }
            && !parts.dropLast().contains { !($0 as NSString).pathExtension.isEmpty || $0 == "node_modules" }
    }

    private struct GroupKey: Hashable { let category: CleanCategory; let location: String }

    private func category(_ entry: PreviewEntry) -> CleanCategory {
        switch entry.section {
        case "User essentials", "App caches", "Application Support", "Apps & utilities", "Cloud & Office": .appCache
        case "Browsers": .browser
        case "Developer tools", "Virtualization": .developer
        case "App leftovers": .orphan
        case "System", "Apple Silicon updates", "Device backups & firmware": .system
        default: .other
        }
    }

    /// `~/Library/Caches/Foo/a` and `~/Library/Caches/Foo/b` share one row.
    private func groupLocation(_ path: String) -> String {
        guard path.hasPrefix(home + "/") else { return (path as NSString).deletingLastPathComponent }
        let parts = path.dropFirst(home.count + 1).split(separator: "/")
        let depth = parts.first == "Library" ? 3 : 2
        return home + "/" + parts.prefix(depth).joined(separator: "/")
    }

    /// Folder names such as `install` or `_cacache` say nothing without the tool they belong to.
    func title(_ location: String) -> String {
        let name = (location as NSString).lastPathComponent
        let parts = location.hasPrefix(home + "/") ? location.dropFirst(home.count + 1).split(separator: "/") : []
        if parts.count == 2, parts[0].hasPrefix("."), parts[0] != ".cache" {
            let editors = [".vscode": "VS Code", ".vscode-insiders": "VS Code Insiders", ".cursor": "Cursor"]
            if name == "extensions", let editor = editors[String(parts[0])] {
                return String(localized: "Old extension versions of \(editor)")
            }
            return "\(parts[0].dropFirst()) · \(name)"
        }
        return location.hasPrefix(home) ? name : String(localized: "System temporary files (\(name))")
    }

    private func single(_ url: URL, category: CleanCategory) -> CleanItem {
        CleanItem(
            category: category, title: url.lastPathComponent, location: url.path,
            requests: [.init(path: url.path, size: FileSize.allocated(at: url), purpose: .userFile)])
    }

    func files(in root: URL, depth: Int, where matches: (URL) -> Bool) -> [URL] {
        let walker = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsPackageDescendants, .skipsHiddenFiles])
        var found: [URL] = []
        while let file = walker?.nextObject() as? URL {
            if Task.isCancelled { break }
            if let level = walker?.level, level >= depth { walker?.skipDescendants() }
            if matches(file) { found.append(file) }
        }
        return found
    }
}
