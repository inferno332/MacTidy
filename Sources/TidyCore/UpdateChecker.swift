// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct AppUpdate: Identifiable, Equatable, Sendable {
    public enum Source: Equatable, Sendable {
        case homebrew(name: String, isCask: Bool)
        case appStore(page: URL)
        case sparkle(app: URL)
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
        case let .sparkle(app): app.path
        }
    }
}

public struct UpdateChecker: Sendable {
    public init() {}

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
        _ = try await CommandRunner.run(brew, ["upgrade", isCask ? "--cask" : "--formula", name])
    }

    /// Names casks after their installed app, and drops those the app's own
    /// feed already reports: Homebrew's record is stale once an app updates itself.
    public static func merge(online: [AppUpdate], homebrew: [AppUpdate], apps: [InstalledApp]) -> [AppUpdate] {
        func key(_ name: String) -> String { name.lowercased().replacing(" ", with: "-") }
        let installed = Dictionary(apps.map { (key($0.name), $0) }) { first, _ in first }
        let reported = Set(online.compactMap(\.app))
        return online + homebrew.compactMap { update in
            guard case let .homebrew(name, true) = update.source, let app = installed[name] else { return update }
            guard !reported.contains(app.url) else { return nil }
            return .init(name: app.name, current: update.current, latest: update.latest, source: update.source, app: app.url)
        }
    }

    /// Asks Apple and each app's own update feed. Failures are skipped: one
    /// unreachable server should not hide the other results.
    public func online(for apps: [InstalledApp]) async -> [AppUpdate] {
        await withTaskGroup(of: AppUpdate?.self) { group in
            for app in apps {
                if app.isAppStore {
                    group.addTask { try? await appStoreUpdate(app) }
                } else if let feed = app.feedURL {
                    group.addTask { try? await sparkleUpdate(app, feed: feed) }
                }
            }
            var found: [AppUpdate] = []
            for await update in group { if let update { found.append(update) } }
            return found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    private func appStoreUpdate(_ app: InstalledApp) async throws -> AppUpdate? {
        var parts = URLComponents(string: "https://itunes.apple.com/lookup")!
        parts.queryItems = [
            .init(name: "bundleId", value: app.bundleID),
            .init(name: "country", value: Locale.current.region?.identifier ?? "US"),
        ]
        struct Response: Decodable {
            struct Result: Decodable { let version: String; let trackViewUrl: URL }
            let results: [Result]
        }
        let data = try await fetch(parts.url!)
        guard let result = try JSONDecoder().decode(Response.self, from: data).results.first,
              result.trackViewUrl.host() == "apps.apple.com",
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

    private func fetch(_ url: URL) async throws -> Data {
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

public enum Version {
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        let new = numbers(candidate), old = numbers(current)
        guard !new.isEmpty, !old.isEmpty else { return false }
        for index in 0..<max(new.count, old.count) {
            let a = index < new.count ? new[index] : 0, b = index < old.count ? old[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    private static func numbers(_ text: String) -> [Int] {
        // "1.2.0-beta" compares as 1.2.0: a prerelease is never offered as newer.
        text.prefix { $0 != "-" && $0 != "+" && $0 != " " }.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
    }
}

/// Reads the newest stable entry of a Sparkle feed.
final class Appcast: NSObject, XMLParserDelegate {
    struct Release: Equatable { let build: String; let display: String; var notes: URL? = nil }

    static func latest(in data: Data, system: String = systemVersion) -> Release? {
        let reader = Appcast(system: system)
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.parse()
        return reader.best
    }

    static var systemVersion: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    /// Only secure pages, and never a link that starts a download.
    private static func page(_ text: String?) -> URL? {
        guard let url = text.flatMap({ URL(string: $0) }), url.scheme?.lowercased() == "https", url.host() != nil,
              !["dmg", "zip", "pkg", "xz", "bz2", "gz", "tar"].contains(url.pathExtension.lowercased()) else { return nil }
        return url
    }

    private let system: String
    private var best: Release?
    private var fields: [String: String] = [:]
    private var text = ""
    private var inDeltas = false
    private init(system: String) { self.system = system }

    func parser(_: XMLParser, didStartElement name: String, namespaceURI _: String?, qualifiedName _: String?,
                attributes: [String: String]) {
        text = ""
        switch name {
        case "item": fields = [:]
        case "sparkle:deltas": inDeltas = true
        case "enclosure" where !inDeltas:
            for key in ["sparkle:version", "sparkle:shortVersionString"] where fields[key] == nil {
                fields[key] = attributes[key]
            }
        default: break
        }
    }

    func parser(_: XMLParser, foundCharacters string: String) { text += string }

    func parser(_: XMLParser, didEndElement name: String, namespaceURI _: String?, qualifiedName _: String?) {
        switch name {
        case "sparkle:deltas": inDeltas = false
        case "sparkle:version", "sparkle:shortVersionString", "sparkle:channel", "sparkle:minimumSystemVersion", "link":
            fields[name] = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // A feed may repeat this per language; the first is the default.
        case "sparkle:releaseNotesLink" where fields[name] == nil:
            fields[name] = text.trimmingCharacters(in: .whitespacesAndNewlines)
        case "item":
            guard let build = fields["sparkle:version"], fields["sparkle:channel"] == nil else { return }
            if let needed = fields["sparkle:minimumSystemVersion"], Version.isNewer(needed, than: system) { return }
            if let best, !Version.isNewer(build, than: best.build) { return }
            best = Release(build: build, display: fields["sparkle:shortVersionString"] ?? build,
                           notes: Self.page(fields["sparkle:releaseNotesLink"]) ?? Self.page(fields["link"]))
        default: break
        }
    }
}
