// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct StartupItem: Identifiable, Equatable, Sendable {
    public enum Scope: String, Sendable { case user, shared, system }
    public let label: String
    public let file: URL
    public let program: String
    public let scope: Scope
    public let isEnabled: Bool
    public let isProgramMissing: Bool
    public var id: String { file.path }
    /// System daemons need administrator rights, so they are shown only.
    public var canToggle: Bool { scope != .system }
    /// The outermost app that contains the program.
    public var appURL: URL? {
        program.range(of: ".app/").map { URL(filePath: program[..<$0.lowerBound] + ".app") }
    }
    public var displayName: String { appURL?.deletingPathExtension().lastPathComponent ?? label }
}

public struct StartupManager: Sendable {
    private let folders: [(URL, StartupItem.Scope)]
    private let launchctl = URL(filePath: "/bin/launchctl")
    private var domain: String { "gui/\(getuid())" }

    public init() {
        self.init(folders: [
            (.libraryDirectory.appending(path: "LaunchAgents"), .user),
            (URL(filePath: "/Library/LaunchAgents"), .shared),
            (URL(filePath: "/Library/LaunchDaemons"), .system),
        ])
    }

    init(folders: [(URL, StartupItem.Scope)]) { self.folders = folders }

    public func items() async -> [StartupItem] {
        let output = try? await CommandRunner.run(launchctl, ["print-disabled", domain])
        let disabled = Self.parseDisabled(String(decoding: output ?? Data(), as: UTF8.self))
        return folders.flatMap { folder, scope -> [StartupItem] in
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return files.filter { $0.pathExtension == "plist" }.compactMap { file in
                Self.read(file, scope: scope, disabled: disabled)
            }
        }
        .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }

    public func setEnabled(_ enabled: Bool, for item: StartupItem) async throws {
        guard item.canToggle else { return }
        let service = "\(domain)/\(item.label)"
        _ = try await CommandRunner.run(launchctl, [enabled ? "enable" : "disable", service])
        // Loading fails harmlessly when the job is already in the wanted state.
        if enabled {
            _ = try? await CommandRunner.run(launchctl, ["bootstrap", domain, item.file.path])
        } else {
            _ = try? await CommandRunner.run(launchctl, ["bootout", service])
        }
    }

    /// Stops a job whose file is about to be removed. Unlike turning it off,
    /// this leaves no record that would block the app after a new install.
    public func unload(_ item: StartupItem) async {
        guard item.canToggle else { return }
        _ = try? await CommandRunner.run(launchctl, ["bootout", "\(domain)/\(item.label)"])
    }

    static func parseDisabled(_ text: String) -> Set<String> {
        Set(text.split(separator: "\n").compactMap { line in
            line.firstMatch(of: /"([^"]+)" => (?:disabled|true)/).map { String($0.1) }
        })
    }

    static func read(_ file: URL, scope: StartupItem.Scope, disabled: Set<String>) -> StartupItem? {
        guard let data = try? Data(contentsOf: file),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let label = plist["Label"] as? String else { return nil }
        let program = plist["Program"] as? String
            ?? (plist["ProgramArguments"] as? [String])?.first ?? plist["BundleProgram"] as? String ?? ""
        return StartupItem(
            label: label, file: file, program: program, scope: scope,
            isEnabled: !disabled.contains(label) && plist["Disabled"] as? Bool != true,
            isProgramMissing: program.hasPrefix("/") && !FileManager.default.fileExists(atPath: program))
    }
}
