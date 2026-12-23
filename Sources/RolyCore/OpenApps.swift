// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct OpenApp: Equatable, Sendable {
    public let bundleID: String
    public let name: String
    /// False for apps that macOS starts again at once, and for background apps.
    public let canQuit: Bool

    public init(bundleID: String, name: String, canQuit: Bool) {
        self.bundleID = bundleID
        self.name = name
        self.canQuit = canQuit
    }
}

/// Finds the open app that a cache belongs to: an exact bundle ID in the path,
/// or the app's exact name as the folder right below a Library folder.
public struct OpenApps: Sendable {
    private let byID: [String: OpenApp]
    private let byName: [String: OpenApp]

    public init(_ apps: [OpenApp] = []) {
        // A bundle ID without a dot could be any folder name.
        byID = Dictionary(apps.filter { $0.bundleID.contains(".") }.map { ($0.bundleID, $0) }) { first, _ in first }
        byName = Dictionary(apps.map { ($0.name.lowercased(), $0) }) { first, _ in first }
    }

    /// Folders where many apps keep their data under their own name, such as `Caches/Microsoft Edge`.
    private static let namedFolders: Set<String> = ["Caches", "Application Support", "Logs", "HTTPStorages", "WebKit"]

    /// The desktop apps that write chats into these folders of the home folder.
    private static let sessionFolders = [
        ".claude/projects": "com.anthropic.claudefordesktop", ".codex/sessions": "com.openai.codex", ".codex/archived_sessions": "com.openai.codex",
    ]

    /// Editors keep a replaced extension loaded until they quit.
    private static let extensionFolders = [
        ".vscode/extensions": "com.microsoft.VSCode", ".vscode-insiders/extensions": "com.microsoft.VSCodeInsiders",
        ".cursor/extensions": "com.todesktop.230313mzl4w4u92",
    ]

    public func owner(of request: RemovalRequest) -> OpenApp? { owner(of: request.path, request.purpose) }
    public func owner(of item: CleanItem) -> OpenApp? {
        item.requests.lazy.compactMap { owner(of: $0.path, $0.purpose) }.first
    }

    private func owner(of path: String, _ purpose: PathGuard.Purpose) -> OpenApp? {
        let parts = path.split(separator: "/").map(String.init)
        if purpose == .userFile { return owner(of: parts, in: Self.sessionFolders) }
        guard purpose == .cache || purpose == .leftover else { return nil }
        if purpose == .cache, let app = owner(of: parts, in: Self.extensionFolders) { return app }
        if let app = parts.lazy.compactMap({ byID[$0] }).first { return app }
        // Settings and saved windows carry the ID with an extension.
        if purpose == .leftover, let name = parts.last as NSString?, ["plist", "savedState"].contains(name.pathExtension),
           let app = byID[name.deletingPathExtension] { return app }
        // By name only right below `~/Library/<folder>`, where the name is the app's own.
        return zip(parts, parts.dropFirst()).lazy.compactMap { folder, name in
            Self.namedFolders.contains(folder) ? byName[name.lowercased()] : nil
        }.first
    }

    private func owner(of parts: [String], in folders: [String: String]) -> OpenApp? {
        zip(parts, parts.dropFirst()).lazy.compactMap { folders["\($0)/\($1)"].flatMap { byID[$0] } }.first
    }
}
