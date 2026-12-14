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
    private(set) var speed: SpeedResult?
    private(set) var isTestingSpeed = false
    private(set) var traffic: [AppTraffic] = []
    private(set) var isMeasuringTraffic = false
    private(set) var addresses: [NetworkAddress] = []
    private(set) var hidesDesktop = false
    private(set) var error: String?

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
        hidesDesktop = CFPreferencesCopyAppValue("CreateDesktop" as CFString, finder) as? Bool == false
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

    private nonisolated static func unmount(_ url: URL) async throws {
        try NSWorkspace().unmountAndEjectDevice(at: url)
    }

    func testSpeed() async {
        isTestingSpeed = true
        defer { isTestingSpeed = false }
        do {
            speed = try await SpeedResult.measure()
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    func measureTraffic() async {
        isMeasuringTraffic = true
        defer { isMeasuringTraffic = false }
        do {
            traffic = try await AppTraffic.measure()
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    func setDesktopHidden(_ isHidden: Bool) async {
        do {
            _ = try await CommandRunner.run(
                URL(filePath: "/usr/bin/defaults"),
                ["write", "com.apple.finder", "CreateDesktop", "-bool", isHidden ? "false" : "true"])
            // Finder reads the setting only when it starts.
            _ = try await CommandRunner.run(URL(filePath: "/usr/bin/killall"), ["Finder"])
            error = nil
        } catch { self.error = error.localizedDescription }
        refresh()
    }
}
