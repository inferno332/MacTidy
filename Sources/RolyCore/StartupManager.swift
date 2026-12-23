// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct StartupManager: Sendable {
    typealias Launchctl = @Sendable ([String]) async throws -> Data
    private let folders: [(URL, StartupItem.Scope)]
    private let launchctl: Launchctl
    private var userDomain: String { "gui/\(getuid())" }

    public init() {
        self.init(folders: [
            (.libraryDirectory.appending(path: "LaunchAgents"), .user),
            (URL(filePath: "/Library/LaunchAgents"), .shared),
            (URL(filePath: "/Library/LaunchDaemons"), .system),
        ])
    }

    init(
        folders: [(URL, StartupItem.Scope)],
        launchctl: @escaping Launchctl = { try await CommandRunner.run(URL(filePath: "/bin/launchctl"), $0) }
    ) {
        self.folders = folders
        self.launchctl = launchctl
    }

    private func domain(of scope: StartupItem.Scope) -> String { scope == .system ? "system" : userDomain }

    public func items() async -> [StartupItem] {
        async let user = overrides(in: userDomain)
        async let system = overrides(in: "system")
        let (userOverrides, systemOverrides) = await (user, system)
        return folders.flatMap { folder, scope -> [StartupItem] in
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return files.filter { $0.pathExtension == "plist" }.compactMap { file in
                Self.read(file, scope: scope, overrides: scope == .system ? systemOverrides : userOverrides)
            }
        }
        .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }

    /// Asks launchd about each item at once. Run it after `items()`, because
    /// every job costs a process.
    public func runtimes(of items: [StartupItem]) async -> [StartupItem.ID: StartupRuntime] {
        await withTaskGroup(of: (StartupItem.ID, StartupRuntime).self) { group in
            for item in items {
                group.addTask { (item.id, await runtime(of: item.label, in: domain(of: item.scope))) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    /// launchd lists a job inside an app only while the user lets it run.
    public func runtimes(of items: [EmbeddedItem]) async -> [EmbeddedItem.ID: StartupRuntime] {
        await withTaskGroup(of: (EmbeddedItem.ID, StartupRuntime).self) { group in
            for item in items {
                group.addTask { (item.id, await runtime(of: item.label, in: item.kind == .daemon ? "system" : userDomain)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    private func runtime(of label: String, in domain: String) async -> StartupRuntime {
        let output = try? await launchctl(["print", "\(domain)/\(label)"])
        return output.map { StartupRuntime.parse("\n" + String(decoding: $0, as: UTF8.self)) } ?? .notLoaded
    }

    private func overrides(in domain: String) async -> [String: Bool] {
        let output = try? await launchctl(["print-disabled", domain])
        return Self.parseDisabled(String(decoding: output ?? Data(), as: UTF8.self))
    }

    public func setEnabled(_ enabled: Bool, for item: StartupItem) async throws {
        guard item.canToggle else { return }
        let service = "\(userDomain)/\(item.label)"
        _ = try await launchctl([enabled ? "enable" : "disable", service])
        // Loading fails harmlessly when the job is already in the wanted state.
        if enabled {
            _ = try? await launchctl(["bootstrap", userDomain, item.file.path])
        } else {
            _ = try? await launchctl(["bootout", service])
        }
    }

    /// Reads the launch file again, because an update or a new install may have brought the program back.
    public func isStillBroken(_ item: StartupItem) -> Bool {
        Self.read(item.file, scope: item.scope, overrides: [:])?.isRemovable == true
    }

    /// Stops a job whose file is about to be removed. Unlike turning it off,
    /// this leaves no record that would block the app after a new install.
    /// False when the job was not running.
    private func unload(_ item: StartupItem) async -> Bool {
        guard item.canToggle else { return false }
        return (try? await launchctl(["bootout", "\(userDomain)/\(item.label)"])) != nil
    }

    /// The launch files among the items. Files picked by hand are never launch files that may move.
    static func launchFiles(in requests: [RemovalRequest]) -> Set<String> {
        Set(requests.filter { $0.purpose != .userFile && LibraryKind(path: $0.path) == .startupItem }.map(\.path))
    }

    /// Stops the jobs of the launch files among the items. launchd keeps a job running when only its file goes.
    /// Returns the jobs it stopped.
    public func unload(before requests: [RemovalRequest]) async -> [StartupItem] {
        let files = Self.launchFiles(in: requests)
        guard !files.isEmpty else { return [] }
        var stopped: [StartupItem] = []
        for item in await items() where files.contains(item.file.path) {
            if await unload(item) { stopped.append(item) }
        }
        return stopped
    }

    /// Starts the stopped jobs whose launch file did not move after all.
    public func reload(_ stopped: [StartupItem], except moved: [TrashedItem]) async {
        let gone = Set(moved.map(\.original.path))
        for item in stopped where !gone.contains(item.file.path) {
            _ = try? await launchctl(["bootstrap", userDomain, item.file.path])
        }
    }

    /// Starts the jobs of launch files that came back from the Trash, as the next login would.
    /// Jobs that are turned off or whose program is missing stay as they are.
    public func load(after restored: [TrashedItem]) async {
        let files = Set(restored.map(\.original.path).filter { LibraryKind(path: $0) == .startupItem })
        guard !files.isEmpty else { return }
        for item in await items() where files.contains(item.file.path) && item.canToggle && item.isEnabled && !item.isProgramMissing {
            _ = try? await launchctl(["bootstrap", userDomain, item.file.path])
        }
    }

    /// Label to whether launchctl has it disabled. An `enable` record also
    /// shows up here, and it wins over a `Disabled` key in the file.
    static func parseDisabled(_ text: String) -> [String: Bool] {
        var states: [String: Bool] = [:]
        for line in text.split(separator: "\n") {
            guard let match = line.firstMatch(of: /"([^"]+)" => (disabled|true|enabled|false)/) else { continue }
            states[String(match.1)] = match.2 == "disabled" || match.2 == "true"
        }
        return states
    }

    static func read(_ file: URL, scope: StartupItem.Scope, overrides: [String: Bool]) -> StartupItem? {
        guard let data = try? Data(contentsOf: file),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let label = plist["Label"] as? String else { return nil }
        let program = plist["Program"] as? String
            ?? (plist["ProgramArguments"] as? [String])?.first ?? plist["BundleProgram"] as? String ?? ""
        let isAbsent = program.hasPrefix("/") && !FileManager.default.fileExists(atPath: program)
        let isOffline = isAbsent && isOnDisconnectedDisk(program)
        return StartupItem(
            label: label, file: file, program: program, scope: scope,
            isEnabled: overrides[label].map { !$0 } ?? (plist["Disabled"] as? Bool != true),
            isProgramMissing: isAbsent && !isOffline, isOnDisconnectedDisk: isOffline,
            behavior: LaunchBehavior(plist))
    }

    /// A path under /Volumes whose drive is not mounted.
    static func isOnDisconnectedDisk(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        guard parts.count > 1, parts[0] == "Volumes" else { return false }
        return !FileManager.default.fileExists(atPath: "/Volumes/\(parts[1])")
    }
}
