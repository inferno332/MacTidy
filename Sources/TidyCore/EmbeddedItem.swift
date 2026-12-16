// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A login item or background job that an app carries inside its bundle. macOS manages these
/// itself, so there is no launch file in the Library and nothing MacTidy could switch.
public struct EmbeddedItem: Identifiable, Equatable, Sendable {
    public enum Kind: Sendable { case loginItem, agent, daemon }
    public let app: URL
    public let label: String
    public let file: URL
    public let kind: Kind
    public var id: String { file.path }
    public var appName: String { app.deletingPathExtension().lastPathComponent }

    public func matches(_ query: String) -> Bool {
        query.split(separator: " ").allSatisfy { word in [appName, label].contains { $0.localizedCaseInsensitiveContains(word) } }
    }

    /// Reads the bundles only, so it also finds items that were never turned on.
    public static func find(in apps: [URL]) -> [EmbeddedItem] {
        apps.flatMap { app in
            let library = app.appending(path: "Contents/Library")
            func items(_ folder: String, _ ending: String, _ kind: Kind, label: (URL) -> String?) -> [EmbeddedItem] {
                let files = (try? FileManager.default.contentsOfDirectory(at: library.appending(path: folder), includingPropertiesForKeys: nil)) ?? []
                return files.filter { $0.pathExtension == ending }.sorted { $0.path < $1.path }.compactMap { file in
                    label(file).map { EmbeddedItem(app: app, label: $0, file: file, kind: kind) }
                }
            }
            return items("LoginItems", "app", .loginItem) { value("CFBundleIdentifier", in: $0.appending(path: "Contents/Info.plist")) }
                + items("LaunchAgents", "plist", .agent) { value("Label", in: $0) }
                + items("LaunchDaemons", "plist", .daemon) { value("Label", in: $0) }
        }
    }

    private static func value(_ key: String, in file: URL) -> String? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])?[key] as? String
    }
}
