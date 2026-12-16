// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Where an Electron app looks for its own updates, from `Contents/Resources/app-update.yml`.
/// MacTidy only reads the newest version from it. The app installs the update itself.
public struct ElectronFeed: Equatable, Sendable {
    public enum Provider: Equatable, Sendable {
        case github(owner: String, repo: String)
        case generic(URL)
    }

    public let provider: Provider

    public static func parse(_ text: String) -> ElectronFeed? {
        var values: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let colon = line.firstIndex(of: ":"), !line.hasPrefix(" ") else { continue }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "'\"")))
            values[String(line[..<colon])] = value
        }
        // Another channel has its own feed file, which is not asked for here.
        guard values["channel"] == nil || values["channel"] == "latest" else { return nil }
        switch values["provider"] {
        case "github":
            guard let owner = values["owner"], let repo = values["repo"], isName(owner), isName(repo) else { return nil }
            return ElectronFeed(provider: .github(owner: owner, repo: repo))
        case "generic":
            guard let url = values["url"].flatMap({ URL(string: $0) }), url.scheme == "https", url.host() != nil else { return nil }
            return ElectronFeed(provider: .generic(url))
        default:
            return nil
        }
    }

    private static func isName(_ text: String) -> Bool { text.wholeMatch(of: /[A-Za-z0-9._-]+/) != nil }

    public var latestURL: URL {
        switch provider {
        case let .github(owner, repo): URL(string: "https://api.github.com/repos/\(owner)/\(repo)/releases/latest")!
        case let .generic(url): url.appending(path: "latest-mac.yml")
        }
    }

    /// The newest version in the answer to `latestURL`, and a page about it when there is one.
    public func latest(in data: Data) -> (version: String, notes: URL?)? {
        switch provider {
        case .github:
            struct Release: Decodable { let tag_name: String; let html_url: URL? }
            guard let release = try? JSONDecoder().decode(Release.self, from: data) else { return nil }
            let page = release.html_url.flatMap { $0.scheme == "https" ? $0 : nil }
            return (Self.version(release.tag_name), page)
        case .generic:
            let text = String(decoding: data, as: UTF8.self)
            guard let version = text.firstMatch(of: /(?m)^version:\s*['"]?([^\s'"]+)/)?.1 else { return nil }
            return (Self.version(String(version)), nil)
        }
    }

    private static func version(_ tag: String) -> String { tag.hasPrefix("v") ? String(tag.dropFirst()) : tag }
}
