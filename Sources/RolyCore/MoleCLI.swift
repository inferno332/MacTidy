// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum MoleError: LocalizedError {
    case notInstalled
    case previewMissing

    public var errorDescription: String? {
        switch self {
        case .notInstalled: String(localized: "Mole CLI not found. Caches, Disk Usage and battery health need it. Install it with Homebrew: brew install mole")
        case .previewMissing: String(localized: "Mole could not create the preview list. Try scanning again.")
        }
    }
}

/// Runs read-only Mole commands. Cleanup commands are exposed only with
/// `--dry-run`: the app moves files itself, after the user selects them.
public struct MoleCLI: Sendable {
    public let executable: URL
    private let previewFile: URL

    public init(executable: URL, home: URL = .homeDirectory) {
        self.executable = executable
        previewFile = home.appending(path: ".config/mole/clean-list.txt")
    }

    public static func locate() throws -> MoleCLI {
        for path in ["/opt/homebrew/bin/mo", "/usr/local/bin/mo"]
        where FileManager.default.isExecutableFile(atPath: path) {
            return MoleCLI(executable: URL(filePath: path))
        }
        throw MoleError.notInstalled
    }

    public static var isInstalled: Bool { (try? locate()) != nil }

    /// The version number from the first line of `mo --version`.
    public func version() async throws -> String {
        let text = String(decoding: try await run(["--version"]), as: UTF8.self)
        return text.firstMatch(of: /\d+(\.\d+)+/).map { String($0.0) } ?? text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func status() async throws -> SystemStatus {
        try MoleJSON.decode(SystemStatus.self, from: await run(["status", "--json"]))
    }

    public func analyze(_ folder: URL) async throws -> DiskReport {
        try MoleJSON.decode(DiskReport.self, from: await run(["analyze", "--json", folder.path]))
    }

    /// `onSection` gets the name of each section as Mole starts it, such as "Browsers".
    public func cleanPreview(onSection: (@Sendable (String) -> Void)? = nil) async throws -> CleanPreview {
        let started = Date.now
        var onLine: (@Sendable (String) -> Void)?
        if let onSection {
            onLine = { line in
                if let section = MolePreview.section(in: line) { onSection(section) }
            }
        }
        let output = try await CommandRunner.run(executable, ["clean", "--dry-run"], onLine: onLine)
        // Mole writes the list to a fixed file. Reject one left by an earlier run.
        let modified = try? FileManager.default
            .attributesOfItem(atPath: previewFile.path)[.modificationDate] as? Date
        guard let modified, modified >= started.addingTimeInterval(-1) else { throw MoleError.previewMissing }
        return CleanPreview(
            entries: MolePreview.parseCleanList(try String(contentsOf: previewFile, encoding: .utf8)),
            managed: MolePreview.parseManaged(String(decoding: output, as: UTF8.self), home: URL.homeDirectory.path))
    }

    public func purgePreview() async throws -> [PreviewEntry] {
        let output = try await run(["purge", "--dry-run"])
        return MolePreview.parsePurge(
            String(decoding: output, as: UTF8.self), home: URL.homeDirectory.path)
    }

    func run(_ arguments: [String]) async throws -> Data {
        try await CommandRunner.run(executable, arguments)
    }
}
