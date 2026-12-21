// SPDX-License-Identifier: GPL-3.0-or-later
import CoreAudio
import CoreMediaIO
import Foundation

/// Follows the microphone and camera through system listeners, so nothing is polled and nothing is recorded.
/// macOS tells which programs use the microphone from 14.2 on, and never which one uses the camera.
@MainActor
public final class CaptureMonitor {
    private let onChange: @MainActor (CaptureUse) -> Void
    private var removals: [() -> Void] = []

    public init(onChange: @escaping @MainActor (CaptureUse) -> Void) {
        self.onChange = onChange
        follow()
    }

    /// Must be called before the monitor is let go.
    public func stop() {
        removals.forEach { $0() }
        removals = []
    }

    /// Programs and cameras come and go, so the listeners are set up again when either list changes.
    private func follow() {
        stop()
        if #available(macOS 14.2, *) {
            listen(Self.system, kAudioHardwarePropertyProcessObjectList) { $0.follow(); $0.report() }
            for process in Self.audioProcesses { listen(process, kAudioProcessPropertyIsRunningInput) { $0.report() } }
        }
        listenCamera(CMIOObjectID(kCMIOObjectSystemObject), CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices)) { $0.follow(); $0.report() }
        for camera in Self.cameras { listenCamera(camera, Self.cameraRunning) { $0.report() } }
    }

    private func report() { onChange(Self.read()) }

    public static func read() -> CaptureUse {
        var use = CaptureUse(isCameraOn: cameras.contains { cameraValue($0, cameraRunning, default: UInt32(0)) != 0 })
        if #available(macOS 14.2, *) {
            let users = audioProcesses.filter { audioValue($0, kAudioProcessPropertyIsRunningInput, default: UInt32(0)) != 0 }
            use.microphone = Set(users.compactMap { program(audioValue($0, kAudioProcessPropertyPID, default: pid_t(0))).flatMap(CaptureUse.name) })
        }
        return use
    }

    private static func program(_ pid: pid_t) -> String? {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        return length > 0 ? String(decoding: path.prefix(Int(length)), as: UTF8.self) : nil
    }

    // MARK: Microphone

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    @available(macOS 14.2, *)
    private static var audioProcesses: [AudioObjectID] {
        var address = audioAddress(kAudioHardwarePropertyProcessObjectList), size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    private static func audioAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        .init(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static func audioValue<Value: BitwiseCopyable>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, default value: Value) -> Value {
        var address = audioAddress(selector), value = value, size = UInt32(MemoryLayout<Value>.size)
        AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        return value
    }

    private func listen(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ action: @escaping @MainActor (CaptureMonitor) -> Void) {
        var address = Self.audioAddress(selector)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in MainActor.assumeIsolated { if let self { action(self) } } }
        guard AudioObjectAddPropertyListenerBlock(id, &address, .main, block) == noErr else { return }
        removals.append {
            var address = Self.audioAddress(selector)
            AudioObjectRemovePropertyListenerBlock(id, &address, .main, block)
        }
    }

    // MARK: Camera

    private static let cameraRunning = CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere)

    private static var cameras: [CMIOObjectID] {
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var address = cameraAddress(CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices)), size = UInt32(0), used = UInt32(0)
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &ids) == noErr else { return [] }
        return ids
    }

    private static func cameraAddress(_ selector: CMIOObjectPropertySelector) -> CMIOObjectPropertyAddress {
        .init(mSelector: selector, mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard),
              mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard))
    }

    private static func cameraValue<Value: BitwiseCopyable>(_ id: CMIOObjectID, _ selector: CMIOObjectPropertySelector, default value: Value) -> Value {
        var address = cameraAddress(selector), value = value, used = UInt32(0)
        CMIOObjectGetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<Value>.size), &used, &value)
        return value
    }

    private func listenCamera(_ id: CMIOObjectID, _ selector: CMIOObjectPropertySelector, _ action: @escaping @MainActor (CaptureMonitor) -> Void) {
        var address = Self.cameraAddress(selector)
        let block: CMIOObjectPropertyListenerBlock = { [weak self] _, _ in MainActor.assumeIsolated { if let self { action(self) } } }
        guard CMIOObjectAddPropertyListenerBlock(id, &address, .main, block) == noErr else { return }
        removals.append {
            var address = Self.cameraAddress(selector)
            CMIOObjectRemovePropertyListenerBlock(id, &address, .main, block)
        }
    }
}
