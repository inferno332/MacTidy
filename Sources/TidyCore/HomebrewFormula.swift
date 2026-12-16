// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A command line tool installed with Homebrew, read from the records Homebrew keeps beside it.
public struct HomebrewFormula: Identifiable, Equatable, Sendable {
    public let name: String
    public let version: String
    public let folder: URL
    public let size: Int64
    /// The user asked for it. Otherwise another tool brought it along.
    public let isRequested: Bool
    /// Installed tools that need this one.
    public internal(set) var neededBy: [String] = []
    public var id: String { folder.path }

    /// For the user to run. MacTidy does not, because Homebrew deletes files permanently.
    /// Nil while another tool needs this one.
    public var uninstallCommand: String? {
        guard neededBy.isEmpty, name.wholeMatch(of: /[a-z0-9][a-z0-9@+._-]*/) != nil else { return nil }
        return "brew uninstall \(name)"
    }

    public static func installed(
        in cellars: [URL] = [URL(filePath: "/opt/homebrew/Cellar"), URL(filePath: "/usr/local/Cellar")]
    ) async -> [HomebrewFormula] {
        cellars.flatMap(read).sorted { $0.size > $1.size }
    }

    private struct Receipt: Decodable {
        struct Dependency: Decodable { let full_name: String }
        let installed_on_request: Bool?
        let runtime_dependencies: [Dependency]?
    }

    private static func read(_ cellar: URL) -> [HomebrewFormula] {
        func children(_ folder: URL) -> [URL] {
            (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        }
        var needs: [String: Set<String>] = [:]
        var formulas: [HomebrewFormula] = children(cellar).compactMap { folder in
            let versions = children(folder).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            guard let latest = versions.last else { return nil }
            let name = folder.lastPathComponent
            let receipts = versions.compactMap { version in
                (try? Data(contentsOf: version.appending(path: "INSTALL_RECEIPT.json"))).flatMap { try? JSONDecoder().decode(Receipt.self, from: $0) }
            }
            for dependency in receipts.flatMap({ $0.runtime_dependencies ?? [] }) {
                // A tool from another source is recorded as "owner/source/name".
                let needed = dependency.full_name.split(separator: "/").last.map(String.init) ?? dependency.full_name
                if needed != name { needs[needed, default: []].insert(name) }
            }
            // Without a record, assume the user wanted it.
            return HomebrewFormula(name: name, version: latest.lastPathComponent, folder: folder, size: FileSize.allocated(at: folder),
                                   isRequested: receipts.isEmpty || receipts.contains { $0.installed_on_request ?? true })
        }
        for index in formulas.indices { formulas[index].neededBy = (needs[formulas[index].name] ?? []).sorted() }
        return formulas
    }
}
