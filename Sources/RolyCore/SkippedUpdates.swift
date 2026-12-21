// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Updates the user does not want to see: one version of an app, or every
/// update of an app.
public struct SkippedUpdates: Equatable, Sendable {
    public enum Reason: Equatable, Sendable { case version(String), app }

    /// The first release kept only IDs, and each of them meant "this app".
    private static let appsKey = "ignoredUpdates"
    private static let versionsKey = "skippedUpdateVersions"

    private var apps: Set<String>
    private var versions: [String: String]

    public init(defaults: UserDefaults = .standard) {
        apps = Set(defaults.stringArray(forKey: Self.appsKey) ?? [])
        versions = defaults.dictionary(forKey: Self.versionsKey) as? [String: String] ?? [:]
    }

    public func reason(for update: AppUpdate) -> Reason? {
        if apps.contains(update.id) { return .app }
        return versions[update.id] == update.latest ? .version(update.latest) : nil
    }

    public func hides(_ update: AppUpdate) -> Bool { reason(for: update) != nil }

    public mutating func skipVersion(of update: AppUpdate) { versions[update.id] = update.latest }
    public mutating func ignoreApp(_ update: AppUpdate) { apps.insert(update.id) }

    public mutating func show(_ update: AppUpdate) {
        apps.remove(update.id)
        versions[update.id] = nil
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(apps.sorted(), forKey: Self.appsKey)
        defaults.set(versions, forKey: Self.versionsKey)
    }
}
