// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum PathRejection: LocalizedError, Equatable {
    case invalid, missing, outsideAllowedArea, protected, excluded
    /// The item, or the copy of it that stays, is not what the scan found.
    case changed, keptCopyChanged
    case inUse(app: String)
    case ownedByTool(String)
    /// A part of a package, such as a movie library. Taking it out can break the whole.
    case insidePackage(String)

    public var errorDescription: String? {
        switch self {
        case .invalid: String(localized: "The path is not valid")
        case .missing: String(localized: "The item no longer exists")
        case .outsideAllowedArea: String(localized: "Outside the area the app may clean")
        case .protected: String(localized: "The item is protected")
        case .excluded: String(localized: "On your Always Skip list")
        case .changed: String(localized: "It changed after the scan. Scan again to see it as it is now.")
        case .keptCopyChanged: String(localized: "The copy that should stay is gone or has changed. Scan again.")
        case let .inUse(app): String(localized: "\(app) is open. Quit it and try again.")
        case let .ownedByTool(tool): String(localized: "\(tool) manages this data. Free the space with its own command.")
        case let .insidePackage(name): String(localized: "It is part of “\(name)”. Removing it can damage the whole. Clean it up in the app that made it.")
        }
    }
}

/// The last check before a file is moved. It does not trust the list a path
/// came from: every path is resolved and tested against fixed rules.
public struct PathGuard: Sendable {
    public enum Purpose: String, Codable, Sendable {
        /// Caches and logs reported by Mole.
        case cache
        /// Files the user picked: projects, installers, disk usage results.
        case userFile
        /// Data left by an app being uninstalled.
        case leftover
        /// An application bundle.
        case app
    }

    let home: String
    let applicationFolders: [String]
    let temporaryFolders: [String]

    public init() {
        let temp = URL.temporaryDirectory.deletingLastPathComponent()
        self.init(
            home: URL.homeDirectory.path,
            applicationFolders: ["/Applications", URL.homeDirectory.path + "/Applications"],
            temporaryFolders: [temp.appending(path: "T").path, temp.appending(path: "C").path])
    }

    init(home: String, applicationFolders: [String], temporaryFolders: [String]) {
        self.home = Self.canonical(home) ?? home
        self.applicationFolders = applicationFolders.map { Self.canonical($0) ?? $0 }
        self.temporaryFolders = temporaryFolders.map { Self.canonical($0) ?? $0 }
    }

    /// Never moved, and nothing inside them is either.
    private static let sealed = [
        ".ssh", ".gnupg", ".aws", ".kube", ".trash", ".config/mole", "library/keychains",
        "library/mobile documents", "library/cloudstorage", "library/mail", "library/safari",
        "library/calendars", "library/accounts", "library/photos", "library/cookies/cookies.binarycookies",
    ]
    private static let sealedSuffixes = [".photoslibrary", ".keychain", ".keychain-db"]

    /// Libraries and bundles that work only as a whole, known even when their app is not installed.
    private static let packageSuffixes = [
        ".imovielibrary", ".fcpbundle", ".tvlibrary", ".musiclibrary", ".theater", ".aplibrary", ".logicx", ".band",
        ".sparsebundle", ".app", ".bundle",
    ]

    /// The outermost package around an item. The item itself may be a package and still move as a whole.
    private func package(around target: String) -> String? {
        let parts = target.dropFirst(home.count + 1).split(separator: "/")
        var folder = home
        for part in parts.dropLast() {
            folder += "/" + part
            if Self.packageSuffixes.contains(where: part.lowercased().hasSuffix)
                || (try? URL(filePath: folder).resourceValues(forKeys: [.isPackageKey]))?.isPackage == true {
                return String(part)
            }
        }
        return nil
    }

    /// Returns the resolved location, which is the one to act on.
    public func validate(_ path: String, for purpose: Purpose) throws -> URL {
        guard path.hasPrefix("/"), path.count > 1, !path.contains("\0"),
              !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { throw PathRejection.invalid }
        let url = URL(filePath: path)
        // Resolve the parent, not the item: a link is moved as a link, but a
        // linked parent must not lead out of the allowed area.
        guard let parent = Self.canonical(url.deletingLastPathComponent().path) else { throw PathRejection.missing }
        let target = (parent == "/" ? "" : parent) + "/" + url.lastPathComponent
        var info = stat()
        guard lstat(target, &info) == 0 else { throw PathRejection.missing }

        if purpose == .app {
            guard target.lowercased().hasSuffix(".app"), applicationFolders.contains(where: { isInside(target, $0) })
            else { throw PathRejection.outsideAllowedArea }
        } else if purpose == .cache, temporaryFolders.contains(where: { isInside(target, $0) }) {
            // Anything below the user's own temporary folders is fair game.
        } else {
            try checkHome(target, purpose)
        }
        let ownBundle = Bundle.main.bundlePath
        if isInside(ownBundle, target) || key(ownBundle) == key(target) { throw PathRejection.protected }
        return URL(filePath: target)
    }

    /// Every rule about the place of an item, asked by the preview and again right before the move.
    func check(_ path: String, for purpose: Purpose, protected: [String]) throws -> URL {
        // Uninstalling the tool may take its data along; picking files out of it may not.
        func checkOwner(_ path: String) throws {
            if purpose == .userFile, let owner = ToolData.at(path, home: home) { throw PathRejection.ownedByTool(owner.tool) }
        }
        try checkOwner(path)
        let url = try validate(path, for: purpose)
        // The path may lead there through a link.
        try checkOwner(url.path)
        if ProtectedPaths.blocks(url.path, protected) || ProtectedPaths.blocks(path, protected) { throw PathRejection.excluded }
        return url
    }

    private func checkHome(_ target: String, _ purpose: Purpose) throws {
        guard isInside(target, home) else { throw PathRejection.outsideAllowedArea }
        // APFS is case-insensitive by default, so compare that way.
        let relative = String(key(target).dropFirst(key(home).count + 1))
        let parts = relative.split(separator: "/").map(String.init)
        for item in Self.sealed
        where relative == item || relative.hasPrefix(item + "/") || item.hasPrefix(relative + "/") {
            throw PathRejection.protected
        }
        if parts.contains(where: { part in Self.sealedSuffixes.contains { part.hasSuffix($0) } }) {
            throw PathRejection.protected
        }
        // Messages keeps the chat history beside its caches.
        if relative.hasPrefix("library/messages"),
           !(parts.count > 3 && ["stickercache", "caches"].contains(parts[2]))
            && !(parts.count == 4 && parts[2] == "stickercache") {
            throw PathRejection.protected
        }
        let roomy = ["application support", "caches", "logs", "developer"]
        switch purpose {
        case .cache, .leftover:
            let isShellCache = purpose == .cache && parts.count == 1 && parts[0].hasPrefix(".zcompdump")
            guard isShellCache || parts.count >= (parts[0] == "library" ? 3 : 2) else { throw PathRejection.protected }
            // Caches are never kept among documents, whatever the list says.
            if purpose == .cache, ["documents", "desktop", "pictures", "movies", "music", "public"].contains(parts[0]) {
                throw PathRejection.protected
            }
            if purpose == .leftover, parts[0] != "library" { throw PathRejection.outsideAllowedArea }
        case .userFile:
            if let name = package(around: target) { throw PathRejection.insidePackage(name) }
            if parts[0] == "library" {
                guard parts.count >= 3, roomy.contains(parts[1]) else { throw PathRejection.protected }
            } else if parts.count == 1 {
                // Top-level folders such as Documents or .config stay.
                var isDirectory: ObjCBool = false
                FileManager.default.fileExists(atPath: target, isDirectory: &isDirectory)
                if isDirectory.boolValue || parts[0].hasPrefix(".") { throw PathRejection.protected }
            }
        case .app:
            throw PathRejection.outsideAllowedArea
        }
    }

    private func key(_ path: String) -> String { path.precomposedStringWithCanonicalMapping.lowercased() }
    private func isInside(_ path: String, _ folder: String) -> Bool { key(path).hasPrefix(key(folder) + "/") }

    static func canonical(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}
