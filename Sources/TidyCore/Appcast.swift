// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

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
