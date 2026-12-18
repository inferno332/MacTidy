// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct AppUpdate: Identifiable, Equatable, Sendable, Codable {
    public enum Source: Equatable, Sendable, Codable {
        case homebrew(name: String, isCask: Bool)
        case appStore(page: URL)
        case sparkle(app: URL)
        /// An Electron app that checks its own releases. MacTidy only tells the version is out.
        case electron(app: URL)
    }
    public let name: String
    public let current: String
    public let latest: String
    public let source: Source
    /// The installed app, when there is one.
    public var app: URL? = nil
    /// A web page about the new version, when the check itself named one.
    public var notes: URL? = nil
    public var isCommandLine: Bool {
        if case .homebrew(_, false) = source { true } else { false }
    }
    public var id: String {
        switch source {
        case let .homebrew(name, isCask): "brew:\(isCask):\(name)"
        case let .appStore(page): page.absoluteString
        case let .sparkle(app), let .electron(app): app.path
        }
    }
}

/// What one round of checking found, and what it could not look at.
public struct UpdateCheck: Equatable, Sendable {
    public var updates: [AppUpdate] = []
    /// Names of the apps or tools whose answer did not arrive.
    public var failed: [String] = []
    /// How many sources were asked.
    public var asked = 0
    /// Apps that have no way to be checked from here.
    public var unchecked = 0
    public init() {}
    /// Nothing was reached, which usually means there is no connection.
    public var isOffline: Bool { asked > 0 && failed.count == asked }
}

/// The last result, kept so the page has something to show after a restart.
public struct UpdateRecord: Codable, Sendable {
    public let date: Date
    public let updates: [AppUpdate]
    public init(date: Date = .now, updates: [AppUpdate]) {
        self.date = date
        self.updates = updates
    }
}

public struct UpdateChecker: Sendable {
    private let fetch: @Sendable (URL) async throws -> Data

    public init() { self.init(fetch: Self.download) }
    init(fetch: @escaping @Sendable (URL) async throws -> Data) { self.fetch = fetch }

    public static var hasHomebrew: Bool { brew != nil }

    private static var brew: URL? {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }.map { URL(filePath: $0) }
    }

    public func homebrew() async throws -> [AppUpdate] {
        guard let brew = Self.brew else { return [] }
        let casks = brew.deletingLastPathComponent().deletingLastPathComponent().appending(path: "Caskroom")
        return try Self.parseBrew(await CommandRunner.run(brew, ["outdated", "--json=v2"])).filter { update in
            guard case let .homebrew(name, true) = update.source else { return true }
            return !Self.isAppGone(cask: casks.appending(path: name))
        }
    }

    /// True when Homebrew still lists a cask whose app was removed. Updating it
    /// would install the app again. Homebrew keeps a link to each app it installed.
    static func isAppGone(cask: URL) -> Bool {
        let files = FileManager.default
        let links = ((try? files.contentsOfDirectory(atPath: cask.path)) ?? []).filter { !$0.hasPrefix(".") }.flatMap { version in
            let folder = cask.appending(path: version).path
            return ((try? files.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".app") }.map { folder + "/" + $0 }
        }
        // fileExists follows the link, so it is false when the target is gone.
        return !links.isEmpty && !links.contains(where: files.fileExists)
    }

    public func upgrade(_ name: String, isCask: Bool) async throws {
        guard let brew = Self.brew else { return }
        let arguments = ["upgrade", isCask ? "--cask" : "--formula", name]
        do {
            // A cask that installs a package needs sudo; this lets macOS ask for the password.
            let askpass = AdminPasswordPrompt.helper.map { ["SUDO_ASKPASS": $0.path] } ?? [:]
            _ = try await CommandRunner.run(brew, arguments, environment: askpass)
        } catch {
            throw UpdateFailure.brew(error, command: (["brew"] + arguments).joined(separator: " "))
        }
    }

    /// Asks Apple and each app's own update feed. One unreachable server does
    /// not hide the other results: it is reported in `failed`.
    public func online(for apps: [InstalledApp]) async -> UpdateCheck {
        await withTaskGroup(of: (InstalledApp, AppUpdate?, Bool).self) { group in
            var result = UpdateCheck()
            for app in apps {
                if app.isAppStore {
                    group.addTask { await attempt(app) { try await appStoreUpdate(app) } }
                } else if let feed = app.feedURL {
                    group.addTask { await attempt(app) { try await sparkleUpdate(app, feed: feed) } }
                } else if let feed = app.electronFeed {
                    group.addTask { await attempt(app) { try await electronUpdate(app, feed: feed) } }
                } else {
                    result.unchecked += 1
                }
            }
            for await (app, update, didFail) in group {
                result.asked += 1
                if didFail { result.failed.append(app.name) }
                if let update { result.updates.append(update) }
            }
            result.updates.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            result.failed.sort { $0.localizedStandardCompare($1) == .orderedAscending }
            return result
        }
    }

    private func attempt(_ app: InstalledApp, _ lookup: () async throws -> AppUpdate?) async -> (InstalledApp, AppUpdate?, Bool) {
        do { return (app, try await lookup(), false) } catch { return (app, nil, true) }
    }

    private func appStoreUpdate(_ app: InstalledApp) async throws -> AppUpdate? {
        var parts = URLComponents(string: "https://itunes.apple.com/lookup")!
        parts.queryItems = [
            .init(name: "bundleId", value: app.bundleID),
            .init(name: "entity", value: "macSoftware"),
            .init(name: "country", value: Locale.current.region?.identifier ?? "US"),
        ]
        return try Self.parseAppStore(try await fetch(parts.url!), for: app)
    }

    /// Only a Mac version that this Mac can run counts. An iPhone or iPad
    /// build of the same app cannot be installed here.
    static func parseAppStore(_ data: Data, for app: InstalledApp, system: String = Appcast.systemVersion) throws -> AppUpdate? {
        struct Response: Decodable {
            struct Result: Decodable {
                let version: String
                let trackViewUrl: URL
                let kind: String?
                let minimumOsVersion: String?
            }
            let results: [Result]
        }
        guard let result = try JSONDecoder().decode(Response.self, from: data).results.first,
              result.kind == "mac-software",
              result.trackViewUrl.host() == "apps.apple.com",
              result.minimumOsVersion.map({ !Version.isNewer($0, than: system) }) ?? true,
              Version.isNewer(result.version, than: app.version) else { return nil }
        return .init(name: app.name, current: app.version, latest: result.version,
                     source: .appStore(page: result.trackViewUrl), app: app.url,
                     notes: result.trackViewUrl.scheme == "https" ? result.trackViewUrl : nil)
    }

    private func sparkleUpdate(_ app: InstalledApp, feed: URL) async throws -> AppUpdate? {
        guard let latest = Appcast.latest(in: try await fetch(feed)),
              Version.isNewer(latest.build, than: app.build) else { return nil }
        return .init(name: app.name, current: app.version, latest: latest.display, source: .sparkle(app: app.url), app: app.url,
                     notes: latest.notes)
    }

    private func electronUpdate(_ app: InstalledApp, feed: ElectronFeed) async throws -> AppUpdate? {
        guard let latest = feed.latest(in: try await fetch(feed.latestURL)),
              Version.isNewer(latest.version, than: app.version) else { return nil }
        return .init(name: app.name, current: app.version, latest: latest.version, source: .electron(app: app.url), app: app.url,
                     notes: latest.notes)
    }

    private static func download(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    static func parseBrew(_ data: Data) throws -> [AppUpdate] {
        struct Outdated: Decodable {
            struct Entry: Decodable {
                let name: String
                let installedVersions: [String]
                let currentVersion: String
                let pinned: Bool?
            }
            let formulae: [Entry]
            let casks: [Entry]
        }
        let outdated = try MoleJSON.decode(Outdated.self, from: data)
        func updates(_ entries: [Outdated.Entry], isCask: Bool) -> [AppUpdate] {
            // Cask versions may carry a build hash after a comma.
            func short(_ text: String) -> String { String(text.prefix { $0 != "," }) }
            return entries.filter { $0.pinned != true }.map {
                .init(name: $0.name, current: short($0.installedVersions.last ?? ""), latest: short($0.currentVersion),
                      source: .homebrew(name: $0.name, isCask: isCask))
            }
        }
        return updates(outdated.casks, isCask: true) + updates(outdated.formulae, isCask: false)
    }
}
