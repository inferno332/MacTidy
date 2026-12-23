// SPDX-License-Identifier: GPL-3.0-or-later
import CoreServices
import Foundation

/// Finds data of apps that are no longer installed. It prefers to miss some:
/// anything from a developer who still has an app here is skipped.
public struct OrphanScanner: Sendable {
    private let library: URL
    private let isKnown: @Sendable (String) -> Bool

    public init() {
        self.init(library: .libraryDirectory) { id in
            // Launch Services also knows apps outside the usual folders.
            (LSCopyApplicationURLsForBundleIdentifier(id as CFString, nil)?.takeRetainedValue() as? [URL])?.isEmpty == false
        }
    }

    init(library: URL, isKnown: @escaping @Sendable (String) -> Bool) {
        self.library = library
        self.isKnown = isKnown
    }

    private static let folders = [
        ("Application Support", ""), ("Caches", ""), ("HTTPStorages", ""), ("WebKit", ""), ("Logs", ""),
        ("Preferences", ".plist"), ("Saved Application State", ".savedState"),
    ]
    /// Command-line tools and shared services that never appear as an app.
    private static let ignoredVendors: Set<String> = ["com.apple", "org.swift", "com.github", "io.github", "org.python", "org.nodejs"]

    public func scan(installed: [InstalledApp], unusedFor days: Int = 30, now: Date = .now) async -> [CleanItem] {
        let vendors = Set(installed.map { Self.vendor($0.bundleID) })
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        var groups: [String: [URL]] = [:], recent = Set<String>()
        for (folder, suffix) in Self.folders {
            let root = library.appending(path: folder)
            for name in (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? [] where name.hasSuffix(suffix) {
                let id = String(name.dropLast(suffix.count))
                guard id.wholeMatch(of: /[A-Za-z][A-Za-z0-9-]*(\.[A-Za-z0-9_-]+){2,}/) != nil else { continue }
                let vendor = Self.vendor(id)
                guard !vendors.contains(vendor), !Self.ignoredVendors.contains(vendor) else { continue }
                let url = root.appending(path: name)
                let changed = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                // One fresh file means something still uses this identifier.
                if changed.map({ $0 > limit }) ?? true { recent.insert(id) }
                groups[id, default: []].append(url)
            }
        }
        return groups.filter { !recent.contains($0.key) && !isKnown($0.key) }.map { id, urls in
            CleanItem(category: .orphan, title: id, location: urls[0].path, requests: urls.map {
                .init(path: $0.path, size: FileSize.allocated(at: $0), purpose: .leftover)
            })
        }
        .sorted { $0.size > $1.size }
    }

    /// Rows whose app was installed again after the scan. Its data is no longer left over.
    public func backAgain(_ items: [CleanItem]) -> [CleanItem] {
        items.filter { $0.category == .orphan && isKnown($0.title) }
    }

    private static func vendor(_ id: String) -> String {
        id.lowercased().split(separator: ".").prefix(2).joined(separator: ".")
    }
}
