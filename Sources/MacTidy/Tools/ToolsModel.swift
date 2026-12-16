// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

@MainActor @Observable
final class ToolsModel {
    struct Volume: Identifiable, Equatable {
        let url: URL
        let name: String
        let free: Int64
        let total: Int64
        var id: URL { url }
    }

    let awake = KeepAwake()
    private(set) var volumes: [Volume] = []
    private(set) var ejecting: Volume.ID?
    private(set) var speed: SpeedRecord?
    @ObservationIgnored private var speedTask: Task<Void, Never>?
    @ObservationIgnored private let speedStore = JSONStore<SpeedRecord>(name: "speed-test.json")
    private(set) var isTestingSpeed = false
    private(set) var addresses: [NetworkAddress] = []
    private(set) var hidesDesktop = false
    /// Hidden the older way, by restarting Finder.
    private(set) var hidesDesktopWithFinder = false
    private static let desktopBeforeKey = "desktopSwitchesBefore"
    private(set) var error: String?

    init() { speed = speedStore.load() }

    func refresh() {
        let keys: Set<URLResourceKey> = [.volumeLocalizedNameKey, .volumeIsEjectableKey, .volumeIsInternalKey,
                                         .volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        let found = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: Array(keys), options: .skipHiddenVolumes) ?? []
        volumes = found.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.volumeIsEjectable == true || values.volumeIsInternal == false, url.path != "/" else { return nil }
            return Volume(url: url, name: values.volumeLocalizedName ?? url.lastPathComponent,
                          free: Int64(values.volumeAvailableCapacity ?? 0), total: Int64(values.volumeTotalCapacity ?? 0))
        }
        addresses = NetworkAddress.current()
        let finder = "com.apple.finder" as CFString
        CFPreferencesAppSynchronize(finder)
        hidesDesktopWithFinder = CFPreferencesCopyAppValue("CreateDesktop" as CFString, finder) as? Bool == false
        hidesDesktop = hidesDesktopWithFinder || DesktopSwitches.current().hidesIcons
    }

    func eject(_ volume: Volume) async {
        ejecting = volume.id
        defer { ejecting = nil }
        do {
            // Waits for pending writes, so keep it off the main thread.
            try await Self.unmount(volume.url)
            error = nil
        } catch { self.error = String(localized: "Could not eject \(volume.name). \(error.localizedDescription)") }
        refresh()
    }

    /// Ejecting one volume takes the others of the same drive with it, so each is looked up again first.
    func ejectAll() async {
        for volume in volumes {
            guard volumes.contains(volume) else { continue }
            await eject(volume)
            if error != nil { return }
        }
    }

    private nonisolated static func unmount(_ url: URL) async throws {
        try NSWorkspace().unmountAndEjectDevice(at: url)
    }

    /// `network` is how the Mac is connected now, saved with the result.
    func startSpeedTest(network: String?) {
        guard speedTask == nil else { return }
        isTestingSpeed = true
        speedTask = Task {
            defer {
                speedTask = nil
                isTestingSpeed = false
            }
            do {
                let record = SpeedRecord(result: try await SpeedResult.measure(), network: network)
                speed = record
                try? speedStore.save(record)
                error = nil
            } catch is CancellationError {
            } catch { self.error = error.localizedDescription }
        }
    }

    func cancelSpeedTest() { speedTask?.cancel() }

    /// Hides or shows the icons and widgets with the switches of System Settings. With `usingFinder`
    /// it hides them by restarting Finder instead. Showing undoes whichever way hid them.
    func setDesktopHidden(_ isHidden: Bool, usingFinder: Bool = false) async {
        do {
            if isHidden {
                if usingFinder { try await setDesktopWithFinder(true) } else { try await hideWithSwitches() }
            } else {
                if DesktopSwitches.current().hidesIcons { try await showWithSwitches() }
                if usingFinder || hidesDesktopWithFinder { try await setDesktopWithFinder(false) }
            }
            error = nil
        } catch { self.error = error.localizedDescription }
        refresh()
    }

    private func hideWithSwitches() async throws {
        let before = DesktopSwitches.current()
        // Already hidden: saving that would make "before" hidden too, with no way back.
        guard !before.hidesIcons else { return }
        UserDefaults.standard.set(try JSONEncoder().encode(before), forKey: Self.desktopBeforeKey)
        try await runDefaults(DesktopSwitches.hideCommands)
    }

    private func showWithSwitches() async throws {
        let defaults = UserDefaults.standard
        let before = defaults.data(forKey: Self.desktopBeforeKey).flatMap { try? JSONDecoder().decode(DesktopSwitches.self, from: $0) }
        try await runDefaults(before?.restoreCommands ?? [DesktopSwitches.showIconsCommand], tolerating: before != nil)
        defaults.removeObject(forKey: Self.desktopBeforeKey)
    }

    private func setDesktopWithFinder(_ isHidden: Bool) async throws {
        try await runDefaults([["write", "com.apple.finder", "CreateDesktop", "-bool", isHidden ? "false" : "true"]])
        // Finder reads the setting only when it starts.
        _ = try await CommandRunner.run(URL(filePath: "/usr/bin/killall"), ["Finder"])
    }

    /// Removing a key that is already gone fails harmlessly, so a restore may tolerate that.
    private func runDefaults(_ commands: [[String]], tolerating: Bool = false) async throws {
        for arguments in commands {
            do { _ = try await CommandRunner.run(URL(filePath: "/usr/bin/defaults"), arguments) } catch where tolerating && arguments[0] == "delete" {}
        }
    }
}
